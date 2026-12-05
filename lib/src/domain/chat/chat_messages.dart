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
    return _users[name];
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
      _messages.deleteRange(since, _messages.find(DataMessage(seq: untilId), true));
    }
  }
}
