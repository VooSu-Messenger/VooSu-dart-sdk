import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';

// Нормализация ответа [FutureManager] в [CtrlMessage]
class ProtocolResponse {
  static CtrlMessage asCtrl(dynamic response) {
    if (response is CtrlMessage) {
      return response;
    }

    if (response is MetaMessage) {
      return CtrlMessage(
        code: 200,
        id: response.id,
        topic: response.topic,
        ts: response.ts,
        text: 'ok',
      );
    }

    return CtrlMessage.fromMessage(response);
  }
}
