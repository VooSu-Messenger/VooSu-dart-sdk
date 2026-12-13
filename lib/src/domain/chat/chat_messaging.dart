part of 'chat.dart';

mixin MessagingMixin on ChatBase {
  @override
  Future getMeta(GetQuery params) {
    return _protocol.getMeta(name ?? '', params);
  }

  @override
  Future loadHistory(int limit, bool forward) {
    var query = startMetaQuery();
    if (forward) {
      query.withLaterData(limit);
    } else {
      query.withEarlierData(limit);
    }

    var future = getMeta(query.build());
    if (!forward) {
      future = future.then((response) {
        final ctrl = ProtocolResponse.asCtrl(response);
        if (ctrl.params != null &&
            (ctrl.params['count'] == null || ctrl.params['count'] == 0)) {
          _noEarlierMsgs = true;
        }
      });
    }

    return future;
  }

  /// Одна страница catch-up: сообщения с seq > [sinceSeq].
  /// Явный [sinceSeq] `0` - окно с начала запроса (последние [limit] строк).
  /// Null при пустом кэше - откат к более ранней истории.
  @override
  Future syncFrom({int? sinceSeq, int limit = 50}) {
    if (sinceSeq == null && maxSeq <= 0) {
      return loadHistory(limit, false);
    }
    final since = sinceSeq ?? maxSeq;
    return getMeta(startMetaQuery().withData(since, null, limit).build());
  }

  Future<CtrlMessage> setMeta(SetParams params) async {
    if (params.tags != null && params.tags!.isNotEmpty) {
      params.tags = Tools.normalizeArray(params.tags!);
    }

    var response = await _protocol.setMeta(name ?? '', params);
    final ctrl = ProtocolResponse.asCtrl(response);

    if (ctrl.code! >= 300) {
      return ctrl;
    }

    if (params.sub != null) {
      params.sub!.topic = name;

      if (ctrl.params != null && ctrl.params['acs'] != null) {
        params.sub!.acs = AccessMode(ctrl.params['acs']);
        params.sub!.updated = ctrl.ts;
      }

      if (params.sub!.user == null) {
        params.sub!.user = _authService.userId;
        params.desc ??= ChatInfo();
      }
      params.sub!.noForwarding = true;

      processMetaSub([params.sub!]);
    }

    if (params.desc != null) {
      if (ctrl.params != null && ctrl.params['acs'] != null) {
        params.desc!.acs = AccessMode(ctrl.params['acs']);
        params.desc!.updated = ctrl.ts;
      }
      processMetaDesc(params.desc!);
    }

    if (params.tags != null) {
      processMetaTags(params.tags!);
    }

    if (params.cred != null) {
      processMetaCreds([params.cred!], true);
    }

    return ctrl;
  }

  Future<CtrlMessage> updateMode(String? userId, String update) {
    var user = userId != null && userId != '' ? subscriber(userId) : null;
    var am = user != null
        ? user.acs!.updateGiven(update).getGiven()
        : getAccessMode().updateWant(update).getWant();
    return setMeta(
      SetParams(
        sub: Dialog(user: userId, mode: am),
      ),
    );
  }

  Future<CtrlMessage> invite(String userId, String mode) {
    return setMeta(
      SetParams(
        sub: Dialog(user: userId, mode: mode),
      ),
    );
  }

  /// Аватар группы / канала: `{set} desc.public.photo` ([fileId] == null - сбросить)
  Future<CtrlMessage> setPhoto(String? fileId) {
    final photo = (fileId == null || fileId.isEmpty) ? DEL_CHAR : fileId;
    return setMeta(SetParams(desc: ChatInfo(public: {'photo': photo})));
  }

  /// Личные настройки диалога: {set} desc.private {muted, pinned, arch}.
  /// Передаются только непустые поля; сервер сохраняет их per-user и возвращает в me sub.private.
  Future<CtrlMessage> setPrefs({bool? muted, bool? pinned, bool? archived}) {
    final patch = DialogPrefs.toPrivatePatch(
      muted: muted,
      pinned: pinned,
      archived: archived,
    );
    if (patch.isEmpty) {
      return Future.error(ArgumentError('нет полей для prefs'));
    }

    return setMeta(SetParams(desc: ChatInfo(private: patch)));
  }

  Future<CtrlMessage> setMuted(bool muted) => setPrefs(muted: muted);

  Future<CtrlMessage> setPinned(bool pinned) => setPrefs(pinned: pinned);

  Future archive(bool archive) => setPrefs(archived: archive);

  Future<CtrlMessage> deleteMessages(List<DelRange> ranges, bool hard) async {
    if (!isOpen) {
      return Future.error(
        Exception('Нельзя удалять сообщения в неактивном чате'),
      );
    }

    ranges.sort((r1, r2) {
      if (r1.low! < r2.low!) {
        return 1;
      }

      if (r1.low == r2.low) {
        return r2.hi == 0 || (r1.hi! >= r2.hi!) == true ? 1 : -1;
      }

      return -1;
    });

    List<DelRange> toSend = [];
    for (var r in ranges) {
      if (r.low! < _configService.appSettings.localSeqId) {
        if (r.hi == null || r.hi! < _configService.appSettings.localSeqId) {
          toSend.add(r);
        } else {
          toSend.add(DelRange(low: r.low, hi: _maxSeq + 1));
        }
      }
    }

    Future<dynamic> result;
    if (toSend.isNotEmpty) {
      result = _protocol.deleteMessages(name ?? '', toSend, hard);
    } else {
      result = Future.value({
        'params': {'del': 0},
      });
    }

    var ctrl = ProtocolResponse.asCtrl(await result);

    if (ctrl.params['del'] > _maxDel) {
      _maxDel = ctrl.params['del'];
    }

    for (var r in ranges) {
      if (r.hi != 0) {
        flushMessageRange(r.low!, r.hi!);
      } else {
        flushMessage(r.low!);
      }
    }

    _updateDeletedRanges();
    onNewMessage.add(null);
    return ctrl;
  }

  Future<CtrlMessage> deleteMessagesAll(bool hard) {
    if (_maxSeq == 0 || _maxSeq <= 0) {
      return Future.value(CtrlMessage());
    }

    return deleteMessages([DelRange(low: 1, hi: _maxSeq + 1, all: true)], hard);
  }

  Future<CtrlMessage> deleteMessagesList(List<int> list, bool hard) {
    list.sort((a, b) => a - b);

    var ranges = <DelRange>[];
    list.map((id) {
      if (ranges.isEmpty) {
        ranges.add(DelRange(low: id));
      } else {
        var prev = ranges[ranges.length - 1];
        if ((prev.hi == null && (id != prev.low! + 1)) || (id > prev.hi!)) {
          ranges.add(DelRange(low: id));
        } else {
          prev.hi = prev.hi != null ? max(prev.hi!, id + 1) : id + 1;
        }
      }
      return ranges;
    });

    return deleteMessages(ranges, hard);
  }

  Future<CtrlMessage> deleteChat(bool hard) async {
    var ctrl = await _protocol.deleteChat(name ?? '', hard);
    resetSubscription();
    _gone();
    return ProtocolResponse.asCtrl(ctrl);
  }

  Future<CtrlMessage> removeChatMember(String userId) async {
    if (!isOpen) {
      return Future.error(
        Exception('Нельзя удалить подписку в неактивном чате'),
      );
    }

    var ctrl = await _protocol.removeChatMember(name ?? '', userId);
    _users.remove(userId);
    onSubsUpdated.add(_users.values.toList());
    return ProtocolResponse.asCtrl(ctrl);
  }
}
