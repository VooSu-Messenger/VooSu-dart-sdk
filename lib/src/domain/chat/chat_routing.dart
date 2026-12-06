part of 'chat.dart';

mixin ChatRoutingMixin on ChatBase {
  @override
  void routeData(DataMessage data) {
    if (data.content != null) {
      if (touched == null) {
        touched = data.ts;
      } else if (touched!.isBefore(data.ts!)) {
        touched = data.ts;
      }
    }

    if (data.seq! > _maxSeq) {
      _maxSeq = data.seq!;
    }

    if (data.seq! < _minSeq || _minSeq == 0) {
      _minSeq = data.seq!;
    }

    if (!data.noForwarding!) {
      _messages.put([data]);
      _updateDeletedRanges();
    }

    onNewMessage.add(data);

    var me = _protocol.getChat(topic_names.TOPIC_ME) as Me;
    me.setMsgReadRecv(
      name ?? '',
      (data.from == null || _protocol.isMe(data.from!)) ? 'read' : 'msg',
      data.seq!,
      data.ts,
    );
  }

  void routeMeta(MetaMessage meta) {
    if (meta.desc != null) {
      _lastDescUpdate = meta.ts!;
      processMetaDesc(meta.desc!);
    }

    if (meta.sub != null && meta.sub!.isNotEmpty) {
      _lastSubsUpdate = meta.ts!;
      processMetaSub(meta.sub!);
    }

    if (meta.del != null) {
      processDelMessages(meta.del!.clear!, meta.del!.delseq!);
    }

    if (meta.tags != null) {
      processMetaTags(meta.tags!);
    }

    if (meta.cred != null) {
      processMetaCreds(meta.cred!, false);
    }

    onMeta.add(meta);
  }

  void routePres(PresMessage pres) {
    Dialog? user;
    switch (pres.what) {
      case 'del':
        processDelMessages(pres.clear!, pres.delseq!);
        break;

      case 'on':
      case 'off':
        user = _users[pres.src];
        if (user != null) {
          user.online = pres.what == 'on';
        } else {
          _loggerService.warn(
            'Обновление presence для неизвестного пользователя${name ?? ''} ${pres.src ?? ''}',
          );
        }
        break;

      case 'term':
        resetSubscription();
        break;

      case 'acs':
        var userId = pres.src ?? _authService.userId;
        user = _users[userId];

        if (user == null) {
          AccessMode? acs = AccessMode(null).updateAll(pres.dacs);
          if (acs.mode != NONE) {
            user = _cacheManager.getUser(userId ?? '');

            if (user == null) {
              user = Dialog(user: userId, acs: acs);
              getMeta(startMetaQuery().withOneSub(null, userId).build());
            } else {
              user.acs = acs;
            }

            user.updated = DateTime.now();
            processMetaSub([user]);
          }
        } else {
          user.acs!.updateAll(pres.dacs);
          processMetaSub([
            Dialog(user: userId, updated: DateTime.now(), acs: user.acs),
          ]);
        }

        break;
      default:
        _loggerService.log(
          'Игнорировано обновление presence ${pres.what ?? ''}',
        );
    }

    onUserStatus.add(pres);
  }

  void routeInfo(InfoMessage info) {
    if (info.what != 'kp') {
      var user = _users[info.from];
      if (user != null) {
        if (info.what == 'recv') {
          user.recv = info.seq;
        }

        if (info.what == 'read') {
          user.read = info.seq;
        }

        if ((user.recv ?? 0) < (user.read ?? 0)) {
          user.recv = user.read;
        }
      }

      if (_protocol.isMe(info.from ?? '')) {
        var me = _protocol.getChat(topic_names.TOPIC_ME) as Me;
        me.setMsgReadRecv(info.topic!, info.what!, info.seq!, null);
      }
    }
    onChatAction.add(info);
  }
}
