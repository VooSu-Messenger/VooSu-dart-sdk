part of 'chat.dart';

mixin MessagesMixin on ChatBase {
  void _note(String what, int seq) {
    if (!isOpen) {
      return;
    }

    var me = _protocol.getChat(topic_names.TOPIC_ME) as Me?;
    var user = _users[_authService.userId];

    var update = false;
    if (user != null) {
      if (what == 'read') {
        if (user.read == null || (user.read ?? 0) < seq) {
          user.read = seq;
          update = true;
        }
      } else if (what == 'recv') {
        if (user.recv == null || (user.recv ?? 0) < seq) {
          user.recv = seq;
          update = true;
        }
      }
    } else if (me != null) {
      update = me.getMsgReadRecv(name ?? '', what) < seq;
    }

    if (update) {
      _protocol.note(name ?? '', what, seq);
    }

    if (me != null) {
      me.setMsgReadRecv(name ?? '', what, seq, null);
    }
  }

  void noteReceive(int seq) {
    _note('recv', seq);
  }

  void noteRead(int? seq) {
    this.seq = seq ?? _maxSeq;
    if (this.seq! > 0) {
      _note('read', this.seq!);
    }
  }

  void sendChatAction() {
    if (isOpen) {
      _protocol.sendChatAction(name ?? '');
    } else {
      throw Exception('INFO: нельзя отправить уведомление в неактивном чате');
    }
  }

  Dialog? userDescription(String userId) {
    return _cacheManager.getUser(userId);
  }

  Dialog? p2pPeerDesc() {
    if (!isP2P()) {
      return null;
    }
    // Peer живёт в `_users` / cache по `usr...`, не по имени `p2p_...`.
    final selfId = _authService.userId;
    for (final entry in _users.entries) {
      if (entry.key != selfId) {
        return entry.value;
      }
    }
    return null;
  }

  Map<String, Dialog> get subscribers {
    return _users;
  }

  List<String> getTags() {
    return [...tags];
  }

  @override
  Dialog? subscriber(String userId) {
    return _users[userId];
  }

  List<DataMessage> get messages {
    return _messages.buffer;
  }

  /// Закрыть внутренние дыры (`hi` > 0).
  /// Пропуск ведущей дыры "загрузить раньше" (`seq == 1`, пока ещё может быть более старая история).
  @override
  Future fillGaps({int limit = 50}) async {
    final deadline = DateTime.now().add(const Duration(seconds: 8));
    var outer = 0;
    while (outer < 20) {
      if (DateTime.now().isAfter(deadline)) {
        return;
      }
      outer++;
      final gaps = messages.where((m) {
        if (m.hi == null || m.hi! <= 0 || m.seq == null) return false;
        // Подгрузку более старой истории оставляем loadHistory / скроллу UI.
        if (m.seq == 1 && !_noEarlierMsgs) return false;
        return true;
      }).toList();
      if (gaps.isEmpty) {
        return;
      }

      var progressed = false;
      for (final gap in List.of(gaps.take(5))) {
        if (DateTime.now().isAfter(deadline)) {
          return;
        }
        var low = gap.seq!;
        final end = gap.hi!;
        if (end < low) continue;

        var inner = 0;
        while (low <= end && inner < 20) {
          if (DateTime.now().isAfter(deadline)) {
            return;
          }
          inner++;
          final response = await getMeta(
            startMetaQuery().withData(low - 1, end + 1, limit).build(),
          );
          final ctrl = ProtocolResponse.asCtrl(response);
          final countRaw = ctrl.params is Map ? ctrl.params['count'] : null;
          final count = countRaw is int
              ? countRaw
              : int.tryParse(countRaw?.toString() ?? '') ?? 0;
          progressed = true;
          if (count < limit) {
            break;
          }
          final filled = messages
              .where(
                (m) =>
                    (m.hi == null || m.hi == 0) &&
                    m.seq != null &&
                    m.seq! >= low &&
                    m.seq! <= end,
              )
              .map((m) => m.seq!)
              .fold<int>(low - 1, (a, b) => a > b ? a : b);
          if (filled < low) {
            break;
          }
          low = filled + 1;
        }
      }
      if (!progressed) {
        return;
      }
    }
  }

  int _msgReceiptCount(String what, int seq) {
    var count = 0;
    if (seq > 0) {
      var me = _authService.userId;
      _users.forEach((key, user) {
        if (user.user != me) {
          if (what == 'recv' && (user.recv ?? 0) >= seq) {
            count++;
          }

          if (what == 'read' && (user.read ?? 0) >= seq) {
            count++;
          }
        }
      });
    }
    return count;
  }

  int msgReadCount(int seq) {
    return _msgReceiptCount('read', seq);
  }

  int msgRecvCount(int seq) {
    return _msgReceiptCount('recv', seq);
  }

  bool msgHasMoreMessages(bool newer) {
    return newer ? seq! > _maxSeq : (_minSeq > 1 && !_noEarlierMsgs);
  }

  bool isNewMessage(int seqId) {
    return _maxSeq <= seqId;
  }

  @override
  DataMessage? flushMessage(int seqId) {
    var idx = _messages.find(DataMessage(seq: seqId), false);
    return idx >= 0 ? _messages.deleteAt(idx) : null;
  }

  @override
  void flushMessageRange(int fromId, int untilId) {
    var since = _messages.find(DataMessage(seq: fromId), true);
    if (since >= 0) {
      _messages.deleteRange(
        since,
        _messages.find(DataMessage(seq: untilId), true),
      );
    }
  }
}
