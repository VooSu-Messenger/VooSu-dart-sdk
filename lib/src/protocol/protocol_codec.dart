import 'dart:convert';

import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/core/utils/tools.dart';

// Кодирование/декодирование wire JSON протокола
class ProtocolCodec {
  const ProtocolCodec();

  static bool isNetworkProbeResponse(String input) => input == '0';

  String encodePacket(Packet packet) {
    final formatted = packet.toMap();
    formatted['id'] = packet.id;
    formatted.keys
        .where(
          (k) =>
              formatted[k] == null ||
              (formatted[k] is Map && (formatted[k] as Map).isEmpty),
        )
        .toList()
        .forEach(formatted.remove);
    return jsonEncode({packet.name: formatted});
  }

  ServerMessage? decodeMessage(String input) {
    final pkt = jsonDecode(input, reviver: Tools.jsonParserHelper);
    if (pkt is! Map<String, dynamic>) {
      return null;
    }

    return ServerMessage.fromMessage(pkt);
  }
}
