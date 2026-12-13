import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/application/auth_operations.dart';
import 'package:voosu_sdk/src/application/messaging_service.dart';
import 'package:voosu_sdk/src/application/packet_gateway.dart';
import 'package:voosu_sdk/src/application/session_service.dart';
import 'package:voosu_sdk/src/application/subscription_service.dart';
import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/domain/chat/del_range.dart';
import 'package:voosu_sdk/src/domain/chat/message.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/transport/connection.dart';
import 'package:voosu_sdk/src/transport/request_tracker.dart';

// Фасад application-слоя: делегирует в gateway и специализированные сервисы
class ClientService {
  ClientService({
    required ConnectionService connection,
    required PacketGenerator packets,
    required FutureManager futures,
    required LoggerService logger,
    required ConfigService config,
    required CacheManager cache,
    required AuthService auth,
    required ChatContext topics,
  }) : _auth = auth {
    _gateway = PacketGateway(
      connection: connection,
      futures: futures,
      logger: logger,
      config: config,
      cache: cache,
    );
    _session = SessionService(_gateway, packets, config);
    _authOps = AuthOperations(_gateway, packets, auth);
    _subscriptions = SubscriptionService(_gateway, packets, cache, topics);
    _messaging = MessagingService(_gateway, packets, config, cache);
  }

  final AuthService _auth;
  late final PacketGateway _gateway;
  late final SessionService _session;
  late final AuthOperations _authOps;
  late final SubscriptionService _subscriptions;
  late final MessagingService _messaging;

  /// Сессия была активна, сервер вернул 401 - одна точка на весь клиент
  void Function()? onUnauthorized;

  // Отправить произвольный пакет (id трекается FutureManager) - используется MediaService
  Future<dynamic> sendPacket(Packet packet) => _gateway.send(packet);

  // Подписка на ack binary-частей ({ctrl} без id, params.what == 'part')
  set onPartAck(void Function(CtrlMessage ctrl)? handler) =>
      _gateway.onPartAck = handler;

  void handleCtrlMessage(CtrlMessage? ctrl) {
    _gateway.handleCtrlMessage(ctrl);
    if (ctrl == null || ctrl.code != 401) {
      return;
    }

    // 401 на {login} до первой успешной авторизации - обычный ответ caller'у.
    // 401 при уже активной сессии - сессия мертва.
    if (!_auth.isAuthorized) {
      return;
    }
    _auth.clear();
    onUnauthorized?.call();
  }

  void handleMetaMessage(MetaMessage? meta) => _gateway.handleMetaMessage(meta);

  void handleDataMessage(DataMessage? data) => _gateway.handleDataMessage(data);

  void handlePresMessage(PresMessage? pres) => _gateway.handlePresMessage(pres);

  void handleInfoMessage(InfoMessage? info) => _gateway.handleInfoMessage(info);

  Future hello({String? deviceToken}) =>
      _session.hello(deviceToken: deviceToken);

  Future<CtrlMessage> login(
    String scheme,
    String secret,
    Map<String, dynamic>? cred,
  ) => _authOps.login(scheme, secret, cred);

  Future<CtrlMessage> changeEmailRequest(String newEmail) =>
      _authOps.changeEmailRequest(newEmail);

  Future<CtrlMessage> changeEmailConfirm(String newEmail, String code) =>
      _authOps.changeEmailConfirm(newEmail, code);

  bool isMe(String userId) => _authOps.isMe(userId);

  Future open(String? topicName, GetQuery getParams, SetParams? setParams) =>
      _subscriptions.subscribe(topicName, getParams, setParams);

  Future close(String topicName, bool unsubscribe) =>
      _subscriptions.leave(topicName, unsubscribe);

  Chat? getChat(String? topicName) => _subscriptions.getChat(topicName);

  Chat createGroupChat() => _subscriptions.createGroupChat();

  Chat createChannel() => _subscriptions.createChannel();

  Chat createPrivateChat(String peerUserId) =>
      _subscriptions.createPrivateChat(peerUserId);

  Message draftMessage(
    String topicName,
    dynamic data, {
    Map<String, dynamic>? head,
  }) => _messaging.draftMessage(topicName, data, head: head);

  Future sendDraft(Message message) => _messaging.sendDraft(message);

  Future getMeta(String topicName, GetQuery params) =>
      _messaging.getMeta(topicName, params);

  Future setMeta(String topicName, SetParams params) =>
      _messaging.setMeta(topicName, params);

  Future deleteMessages(String topicName, List<DelRange> ranges, bool hard) =>
      _messaging.deleteMessages(topicName, ranges, hard);

  Future deleteChat(String topicName, bool hard) =>
      _messaging.deleteChat(topicName, hard);

  Future removeChatMember(String topicName, String userId) =>
      _messaging.removeChatMember(topicName, userId);

  Future deleteCredential(String method, String value) =>
      _messaging.deleteCredential(method, value);

  Future deleteAccount(bool hard) => _messaging.deleteAccount(hard);

  Future note(String topicName, String what, int seq) =>
      _messaging.note(topicName, what, seq);

  Future sendChatAction(String topicName) =>
      _messaging.sendChatAction(topicName);
}
