part of 'chat.dart';

mixin MetaMixin on ChatBase {
  @override
  void processMetaDesc(ChatInfo desc) {
    if (Tools.isP2PTopicName(name!)) {
      desc.defacs = null;
    }

    acs = desc.acs ?? acs;
    clear = desc.clear ?? clear;
    created = desc.created ?? created;
    defacs = desc.defacs ?? defacs;
    private = _mergeJsonMap(private, desc.private);
    public = _mergeJsonMap(public, desc.public);
    read = desc.read ?? read;
    recv = desc.recv ?? recv;
    seq = desc.seq ?? seq;
    status = desc.status ?? status;
    updated = desc.updated ?? updated;
    touched = desc.touched ?? touched;

    if (name == topic_names.TOPIC_ME && desc.noForwarding != true) {
      var me = _protocol.getChat(topic_names.TOPIC_ME);
      if (me != null) {
        me.processMetaSub([
          Dialog(
            noForwarding: true,
            topic: name,
            updated: updated,
            touched: touched,
            acs: desc.acs,
            seq: desc.seq,
            read: desc.read,
            recv: desc.recv,
            public: desc.public,
            private: desc.private,
          ),
        ]);
      }
    }

    onMetaDesc.add(this);
  }

  @override
  void processMetaSub(List<Dialog> subscriptions) {
    for (var sub in subscriptions) {
      Dialog user;
      if (sub.deleted == null) {
        if (_protocol.isMe(sub.user!) && sub.acs != null) {
          processMetaDesc(
            ChatInfo(
              updated: sub.updated ?? DateTime.now(),
              touched: sub.updated,
              acs: sub.acs,
            ),
          );
        }
        user = _updateCachedUser(sub.user!, sub)!;
      } else {
        _users.remove(sub.user);
        user = sub;
      }

      onMetaSub.add(user);
    }
  }

  @override
  void processMetaTags(List<String> tags) {
    if (tags.isNotEmpty && tags[0] == DEL_CHAR) {
      tags = [];
    }

    this.tags = tags;
    onTagsUpdated.add(tags);
  }

  @override
  void processMetaCreds(List<Credential> cred, bool update) {}

  @override
  void processDelMessages(int clear, List<DeleteTransactionRange> delseq) {
    _maxDel = max(clear, _maxDel);

    if (this.clear != null) {
      this.clear = max(clear, this.clear!);
    }

    var count = 0;
    for (var range in delseq) {
      if (range.hi == null || range.hi == 0) {
        count++;
        flushMessage(range.low!);
      } else {
        for (var i = range.low ?? 0; i < range.hi!; i++) {
          count++;
          flushMessage(i);
        }
      }
    }

    if (count > 0) {
      _updateDeletedRanges();
      onNewMessage.add(null);
    }
  }

  void allMessagesReceived(int count) {
    _updateDeletedRanges();
    onAllMessagesReceived.add(count);
  }

  @override
  void resetSubscription() {
    isOpen = false;
  }

  @override
  void dropLocalState() {
    resetSubscription();
    _gone();
  }

  @override
  void _gone() {
    _messages.reset();
    _users.removeWhere((key, value) => true);
    acs = AccessMode(null);
    private = null;
    public = null;
    _maxSeq = 0;
    _minSeq = 0;
    isOpen = false;
  }

  Dialog? _updateCachedUser(String userId, Dialog object) {
    var cached = _cacheManager.getUser(userId);

    if (cached != null) {
      cached.acs = object.acs ?? cached.acs;
      cached.clear = object.clear ?? cached.clear;
      cached.created = object.created ?? cached.created;
      cached.deleted = object.deleted ?? cached.deleted;
      cached.mode = object.mode ?? cached.mode;
      cached.noForwarding = object.noForwarding ?? cached.noForwarding;
      cached.online = object.online ?? cached.online;
      cached.private = object.private ?? cached.private;
      cached.public = object.public ?? cached.public;
      cached.read = object.read ?? cached.read;
      cached.recv = object.recv ?? cached.recv;
      cached.seen = object.seen ?? cached.seen;
      cached.topic = object.topic ?? cached.topic;
      cached.touched = object.touched ?? cached.touched;
      cached.updated = object.updated ?? cached.updated;
      cached.user = object.user ?? cached.user;
      if (object.seq != null) {
        cached.seq = max(cached.seq ?? 0, object.seq ?? 0);
      }

      if (object.unread != null) {
        cached.unread = object.unread;
      } else if (cached.seq != null) {
        cached.unread = (cached.seq ?? 0) - (cached.read ?? 0);
      }
      _cacheManager.putUser(userId, cached);
    } else {
      _cacheManager.putUser(userId, object);
      cached = object;
    }

    _users[userId] = cached;
    return _users[userId];
  }

  @override
  void _updateDeletedRanges() {
    MessageGaps.updateDeletedRanges(
      messages: _messages,
      minSeq: _minSeq,
      noEarlierMsgs: _noEarlierMsgs,
      localSeqId: _configService.appSettings.localSeqId,
      topicSeq: seq ?? 0,
      maxSeq: _maxSeq,
    );
  }

  // Частичный {set} (например только `un`) не должен затирать остальные ключи.
  // `null` / DEL_CHAR в incoming - удаление ключа (сброс photo и т.п.).
  dynamic _mergeJsonMap(dynamic current, dynamic incoming) {
    if (incoming == null) {
      return current;
    }

    if (current is Map && incoming is Map) {
      final out = <String, dynamic>{
        ...Map<String, dynamic>.from(current),
        ...Map<String, dynamic>.from(incoming),
      };
      out.removeWhere((_, v) => v == null || v == DEL_CHAR);
      return out;
    }

    if (incoming is Map) {
      final out = Map<String, dynamic>.from(incoming);
      out.removeWhere((_, v) => v == null || v == DEL_CHAR);
      return out;
    }

    return incoming;
  }
}
