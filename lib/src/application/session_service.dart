import 'package:voosu_sdk/src/application/packet_gateway.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;

// Сессия: hello, device token
class SessionService {
  SessionService(this._gateway, this._packets, this._config);

  final PacketGateway _gateway;
  final PacketGenerator _packets;
  final ConfigService _config;

  Future hello({String? deviceToken}) {
    if (deviceToken != null) {
      _config.deviceToken = deviceToken;
    }

    return _gateway.send(_packets.generate(packet_types.Hi, null));
  }
}
