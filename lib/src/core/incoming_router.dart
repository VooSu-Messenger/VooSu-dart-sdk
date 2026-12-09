import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';

// Маршрутизация входящих пакетов сервера в обработчики протокола
class IncomingMessageRouter {
  final ClientService _protocol;

  IncomingMessageRouter(this._protocol);

  void route(ServerMessage message) {
    // Обрабатываем каждую ветку - в одном JSON-кадре могут быть ctrl+meta и др
    if (message.ctrl != null) {
      _protocol.handleCtrlMessage(message.ctrl);
    }

    if (message.meta != null) {
      _protocol.handleMetaMessage(message.meta);
    }

    if (message.data != null) {
      _protocol.handleDataMessage(message.data);
    }

    if (message.pres != null) {
      _protocol.handlePresMessage(message.pres);
    }

    if (message.info != null) {
      _protocol.handleInfoMessage(message.info);
    }
  }
}
