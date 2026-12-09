part of 'chat.dart';

mixin ChatSubscribeMixin on ChatBase {
  Future<CtrlMessage> open(GetQuery getParams, SetParams? setParams) async {
    if (isOpen) {
      return Future.error(Exception('на чат уже подписаны'));
    }

    var response = await _protocol.open(
      name ?? topic_names.TOPIC_NEW,
      getParams,
      setParams,
    );
    var ctrl = response is CtrlMessage ? response : null;
    var meta = response is MetaMessage ? response : null;

    // Meta-first / meta-only {sub}: подписка уже живая - помечаем open.
    if (meta != null && ctrl == null) {
      isOpen = true;
      return CtrlMessage(code: 200, topic: name, ts: DateTime.now());
    }

    if (ctrl == null) {
      return CtrlMessage(code: 500);
    }

    if ((ctrl.code ?? 500) >= 300) {
      return ctrl;
    }

    isOpen = true;
    acs = (ctrl.params != null && ctrl.params['acs'] != null)
        ? AccessMode(ctrl.params['acs'])
        : acs;

    if (_new) {
      _new = false;
      final oldName = name;
      name = ctrl.topic!;
      created = ctrl.ts!;
      updated = ctrl.ts!;

      // После P2P/new сервер может сменить topic - перекидываем кэш
      if (oldName != null &&
          name != null &&
          oldName != name &&
          oldName != topic_names.TOPIC_ME &&
          oldName != topic_names.TOPIC_FND) {
        _cacheManager.delete('topic', oldName);
        _cacheManager.put('topic', name!, this);
      }

      if (name != topic_names.TOPIC_ME && name != topic_names.TOPIC_FND) {
        var me = _protocol.getChat(topic_names.TOPIC_ME) as Me?;
        if (me != null) {
          me.processMetaSub([
            Dialog(
              noForwarding: true,
              topic: name,
              created: ctrl.ts,
              updated: ctrl.ts,
              acs: acs,
              public: setParams?.desc?.public ?? public,
            ),
          ]);
        }
      }

      if (setParams != null && setParams.desc != null) {
        setParams.desc!.noForwarding = true;
        processMetaDesc(setParams.desc!);
      }
    }
    return ctrl;
  }

  Future<CtrlMessage?> sendMessage(dynamic content, {bool echo = true}) async {
    if (!isOpen) {
      return Future.error(Exception('Нельзя публиковать в неактивном чате'));
    }

    final message = _protocol.draftMessage(name ?? '', content, echo);
    message.setStatus(message_status.SENDING);

    try {
      var response = await _protocol.sendDraft(message);
      CtrlMessage? ctrl;
      if (response is CtrlMessage) {
        ctrl = response;
      } else if (response is Map<String, dynamic>) {
        ctrl = CtrlMessage.fromMessage(response);
      }

      if (ctrl != null) {
        message.ts = ctrl.ts;
        var seq = ctrl.params['seq'];
        if (seq != null) {
          message.setStatus(message_status.SENT);
        }
        routeData(message.asDataMessage(_authService.userId ?? '', seq));
      }
      return ctrl;
    } catch (e) {
      _loggerService.warn('Сообщение отклонено сервером');
      _loggerService.warn(e.toString());
      message.setStatus(message_status.FAILED);
      onNewMessage.add(null);
      return Future.value(CtrlMessage());
    }
  }

  Future<CtrlMessage> close(bool unsubscribe) async {
    if (!isOpen && !unsubscribe) {
      return Future.error(Exception('Чат не открыт'));
    }

    final topicName = name;
    var ctrl = await _protocol.close(name ?? '', unsubscribe);
    resetSubscription();
    if (unsubscribe) {
      _cacheManager.delete('topic', topicName ?? '');
      // Убираем из roster me, иначе группа остаётся в списке
      final me = _protocol.getChat(topic_names.TOPIC_ME);
      if (me is Me && topicName != null) {
        me.processMetaSub([Dialog(topic: topicName, deleted: DateTime.now())]);
      }
      _gone();
    }

    return ProtocolResponse.asCtrl(ctrl);
  }
}
