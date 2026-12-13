part of 'me.dart';

mixin MeMetaMixin on MeBase {
  @override
  void processMetaDesc(ChatInfo desc) {
    var turnOff =
        (desc.acs != null && !desc.acs!.isPresencer(null)) &&
        acs.isPresencer(null);

    // Полный merge через Chat.processMetaDesc не вызываем - Me свой desc
    acs = desc.acs ?? acs;
    clear = desc.clear ?? clear;
    created = desc.created ?? created;
    defacs = desc.defacs ?? defacs;
    if (desc.private != null) {
      if (private is Map && desc.private is Map) {
        private = <String, dynamic>{
          ...Map<String, dynamic>.from(private as Map),
          ...Map<String, dynamic>.from(desc.private as Map),
        };
      } else {
        private = desc.private;
      }
    }
    if (desc.public != null) {
      if (public is Map && desc.public is Map) {
        final merged = <String, dynamic>{
          ...Map<String, dynamic>.from(public as Map),
          ...Map<String, dynamic>.from(desc.public as Map),
        };
        merged.removeWhere((_, v) => v == null || v == DEL_CHAR);
        public = merged;
      } else if (desc.public is Map) {
        final merged = Map<String, dynamic>.from(desc.public as Map);
        merged.removeWhere((_, v) => v == null || v == DEL_CHAR);
        public = merged;
      } else {
        public = desc.public;
      }
    }
    read = desc.read ?? read;
    recv = desc.recv ?? recv;
    seq = desc.seq ?? seq;
    status = desc.status ?? status;
    updated = desc.updated ?? updated;
    touched = desc.touched ?? touched;

    if (turnOff) {
      _contacts.forEach((key, cont) {
        if (cont.online == true) {
          cont.online = false;
          if (cont.seen != null) {
            cont.seen!.when = DateTime.now();
          } else {
            cont.seen = Seen(when: DateTime.now());
          }
          onContactUpdate.add(ContactUpdateEvent('off', cont));
        }
      });
    }

    onMetaDesc.add(this);
  }

  @override
  void processMetaSub(List<Dialog> subscriptions) {
    for (var sub in subscriptions) {
      var topicName = sub.topic;
      if (topicName == topic_names.TOPIC_FND ||
          topicName == topic_names.TOPIC_ME) {
        continue;
      }

      var cont = Dialog();
      if (sub.deleted != null) {
        _contacts.remove(topicName);
        cacheManager.delete('topic', topicName ?? '');
      } else {
        if (sub.seq != null) {
          sub.seq = sub.seq ?? 0;
          sub.recv = sub.recv ?? 0;
          sub.read = sub.read ?? 0;
          sub.unread = (sub.seq ?? 0) - (sub.read ?? 0);
        }

        var cached = _contacts[topicName];
        if (cached != null) {
          cached.acs = sub.acs ?? cached.acs;
          cached.clear = sub.clear ?? cached.clear;
          cached.created = sub.created ?? cached.created;
          cached.deleted = sub.deleted ?? cached.deleted;
          cached.mode = sub.mode ?? cached.mode;
          cached.noForwarding = sub.noForwarding ?? cached.noForwarding;
          cached.online = sub.online ?? cached.online;
          // private (muted/pinned/arch): частичный patch не должен затирать остальные ключи
          if (sub.private is Map && cached.private is Map) {
            cached.private = <String, dynamic>{
              ...Map<String, dynamic>.from(cached.private as Map),
              ...Map<String, dynamic>.from(sub.private as Map),
            };
          } else {
            cached.private = sub.private ?? cached.private;
          }
          cached.public = mergePublicFields(cached.public, sub.public);
          cached.read = sub.read ?? cached.read;
          cached.recv = sub.recv ?? cached.recv;
          cached.seen = sub.seen ?? cached.seen;
          cached.topic = sub.topic ?? cached.topic;
          cached.touched = sub.touched ?? cached.touched;
          cached.updated = sub.updated ?? cached.updated;
          cached.user = sub.user ?? cached.user;
          if (sub.seq != null) {
            cached.seq = max(cached.seq ?? 0, sub.seq ?? 0);
          }

          if (sub.unread != null) {
            cached.unread = sub.unread;
          } else if (cached.seq != null) {
            cached.unread = (cached.seq ?? 0) - (cached.read ?? 0);
          }

          if (sub.lastMessage != null) {
            final incomingSeq = sub.lastMessage!.seq ?? 0;
            final cachedSeq = cached.lastMessage?.seq ?? 0;
            if (incomingSeq >= cachedSeq) {
              cached.lastMessage = sub.lastMessage;
            }
          }
        } else {
          cached = sub;
          _contacts[(topicName ?? '')] = sub;
        }
        cont = cached;

        // Ключ пользователя - peer id (`usr...`), не topic `p2p_...`.
        final peerUserId = cont.user;
        if (peerUserId != null && peerUserId.isNotEmpty) {
          cacheManager.putUser(peerUserId, cont);
        }

        if (sub.noForwarding == false || sub.noForwarding == null) {
          var topic = voosuService.getChat(topicName);
          if (topic != null) {
            sub.noForwarding = true;
            topic.processMetaDesc(sub.asDesc());
          }
        }
      }

      onMetaSub.add(cont);
    }

    onSubsUpdated.add(_contacts.values.toList());
  }

  @override
  void processMetaCreds(List<Credential> cred, bool update) {
    if (cred.length == 1 && cred[0].meth == DEL_CHAR) {
      cred = [];
    }

    if (update) {
      for (var cr in cred) {
        var idx = _credentials.indexWhere((el) {
          return el.meth == cr.meth && el.val == cr.val;
        });

        if (cr.val != null) {
          if (idx < 0) {
            if (cr.done == false || cr.done == null) {
              idx = _credentials.indexWhere((el) {
                return el.meth == cr.meth &&
                    (el.done == false || cr.done == null);
              });

              if (idx >= 0) {
                _credentials.removeAt(idx);
              }
            }

            _credentials.add(cr);
          } else {
            _credentials[idx].done = cr.done;
          }
        } else if (cr.resp != null) {
          idx = _credentials.indexWhere((el) {
            return el.meth == cr.meth && (el.done == false || cr.done == null);
          });

          if (idx >= 0) {
            _credentials[idx].done = true;
          }
        }
      }
    } else {
      _credentials = cred;
    }

    onCredsUpdated.add(_credentials);
  }
}
