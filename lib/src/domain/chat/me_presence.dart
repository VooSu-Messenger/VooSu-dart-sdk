part of 'me.dart';

mixin MePresenceMixin on MeBase {
  @override
  void routePres(PresMessage pres) {
    if (pres.what == 'term') {
      resetSubscription();
      return;
    }

    if (pres.what == 'upd' && pres.src == topic_names.TOPIC_ME) {
      getMeta(startMetaQuery().withDesc(null).build());
      return;
    }

    var cont = _contacts[pres.src];
    if (cont != null) {
      switch (pres.what) {
        case 'on':
          cont.online = true;
          break;
        case 'off':
          // `ls` - время ухода в офлайн с сервера; иначе локальное now
          final lastSeenAt = pres.ls ?? DateTime.now();
          if (cont.online == true || pres.ls != null) {
            cont.online = false;
            if (cont.seen != null) {
              cont.seen?.when = lastSeenAt;
            } else {
              cont.seen = Seen(when: lastSeenAt);
            }
          }
          break;
        case 'msg':
          cont.touched = pres.ts ?? DateTime.now();
          cont.seq = (pres.seq ?? 0) | 0;
          if (pres.act == null || voosuService.isMe(pres.act ?? '')) {
            cont.read = cont.read != null && cont.read != 0
                ? max((cont.read ?? 0), (cont.seq ?? 0))
                : cont.seq;
            cont.recv = cont.recv != null && cont.recv != 0
                ? max((cont.read ?? 0), (cont.recv ?? 0))
                : cont.read;
          }
          cont.unread = (cont.seq ?? 0) - ((cont.read ?? 0) | 0);
          break;
        case 'upd':
          getMeta(startMetaQuery().withLaterOneSub(pres.src).build());
          break;
        case 'acs':
          if (cont.acs != null) {
            cont.acs?.updateAll(pres.dacs);
          } else {
            cont.acs = AccessMode(null).updateAll(pres.dacs);
          }
          cont.touched = DateTime.now();
          break;
        case 'ua':
          cont.seen = Seen(when: DateTime.now(), ua: pres.ua);
          break;
        case 'recv':
          pres.seq = (pres.seq ?? 0) | 0;
          cont.recv = cont.recv != null && cont.recv != 0
              ? max((cont.recv ?? 0), (pres.seq ?? 0))
              : pres.seq;
          break;
        case 'read':
          pres.seq = (pres.seq ?? 0) | 0;
          cont.read = cont.read != null && cont.read != 0
              ? max((cont.read ?? 0), (pres.seq ?? 0))
              : pres.seq;
          cont.recv = cont.recv != null && cont.recv != 0
              ? max((cont.read ?? 0), (cont.recv ?? 0))
              : cont.recv;
          cont.unread = (cont.seq ?? 0) - (cont.read ?? 0);
          break;
        case 'gone':
          _contacts.remove(pres.src);
          cacheManager.delete('topic', pres.src ?? '');
          break;
        case 'del':
          break;
        default:
          loggerService.log(
            "Неподдерживаемое обновление статуса присутствия в 'me' ${pres.what ?? ''}",
          );
      }

      onContactUpdate.add(ContactUpdateEvent(pres.what!, cont));
    } else {
      if (pres.what == 'acs') {
        AccessMode? acs = AccessMode(pres.dacs);

        if (acs.mode == INVALID) {
          loggerService.error(
            'Некорректное обновление режима доступа ${pres.src ?? ''} ${pres.dacs}',
          );
          return;
        } else if (acs.mode == NONE) {
          loggerService.warn(
            'Удаление несуществующей подписки ${pres.src ?? ''} ${pres.dacs}',
          );
        } else {
          getMeta(startMetaQuery().withOneSub(null, pres.src).build());
          _contacts[pres.src ?? ''] = Dialog(
            touched: DateTime.now(),
            topic: pres.src,
            online: false,
            acs: acs,
          );
        }
      } else if (pres.what == 'msg' && (pres.src ?? '').isNotEmpty) {
        // Неизвестный диалог: заглушка и обновление sub meta для preview/seq
        final stub = Dialog(
          topic: pres.src,
          touched: pres.ts ?? DateTime.now(),
          seq: (pres.seq ?? 0) | 0,
          unread: (pres.seq ?? 0) | 0,
          online: false,
        );
        _contacts[pres.src!] = stub;
        onContactUpdate.add(ContactUpdateEvent('msg', stub));
        getMeta(startMetaQuery().withOneSub(null, pres.src).build());
      } else if (pres.what == 'tags') {
        getMeta(startMetaQuery().withTags().build());
      }
    }

    onUserStatus.add(pres);
  }
}
