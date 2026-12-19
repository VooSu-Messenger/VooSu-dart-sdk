import 'dart:typed_data';

import 'package:voosu_sdk/src/protocol/binary/vmsg.dart' as vmsg;
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';

class ProtocolCodec {
  const ProtocolCodec();

  Uint8List encodePacket(Packet packet) => vmsg.encodePacket(packet);

  ServerMessage? decodeFrame(Uint8List raw) => vmsg.decodeServerMessage(raw);
}
