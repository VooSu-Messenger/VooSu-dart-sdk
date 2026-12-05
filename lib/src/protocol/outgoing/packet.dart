import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';

class Packet {
  String? id;
  String? name;
  PacketData? data;

  bool failed = false;
  bool sending = false;

  Packet(this.name, this.data, this.id);

  Map<String, dynamic> toMap() {
    return data?.toMap() ?? {};
  }
}
