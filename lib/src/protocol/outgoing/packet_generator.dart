import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/protocol/shared/server_configuration.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';
import 'package:voosu_sdk/src/protocol/outgoing/up_packet_data.dart';
import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';

class PacketGenerator {
  final ConfigService _configService;

  PacketGenerator(this._configService);

  Packet generate(String type, String? topicName) {
    PacketData packetData;
    switch (type) {
      case packet_types.Hi:
        packetData = HiPacketData(
          ver: protocolVer,
          build: _configService.appBuild,
          ua: _configService.userAgent,
          dev: _configService.deviceToken,
          lang: _configService.humanLanguage,
          platf: _configService.platform,
        );
        break;

      case packet_types.Login:
        packetData = LoginPacketData(scheme: null, secret: null, cred: null);
        break;

      case packet_types.Sub:
        packetData = SubPacketData(topic: topicName, set: null, get: null);
        break;

      case packet_types.Leave:
        packetData = LeavePacketData(topic: topicName, unsub: false);
        break;

      case packet_types.Pub:
        packetData = PubPacketData(
          topic: topicName,
          content: null,
          head: null,
          from: null,
          seq: null,
          ts: null,
        );
        break;

      case packet_types.Get:
        packetData = GetPacketData(
          topic: topicName,
          what: null,
          desc: null,
          sub: null,
          data: null,
        );
        break;

      case packet_types.Set:
        packetData = SetPacketData(
          topic: topicName,
          desc: null,
          sub: null,
          tags: null,
        );
        break;

      case packet_types.Del:
        packetData = DelPacketData(
          topic: topicName,
          what: null,
          delseq: null,
          hard: false,
          user: null,
          cred: null,
        );
        break;

      case packet_types.Note:
        packetData = NotePacketData(topic: topicName, seq: null, what: null);
        break;

      case packet_types.Up:
        packetData = UpPacketData();
        break;
      default:
        throw UnsupportedError('Неподдерживаемый тип пакета: $type');
    }

    return Packet(type, packetData, Tools.getNextUniqueId());
  }
}
