import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/application/packet_gateway.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;

// Операции {login}
class AuthOperations {
  AuthOperations(this._gateway, this._packets, this._auth);

  final PacketGateway _gateway;
  final PacketGenerator _packets;
  final AuthService _auth;

  Future<CtrlMessage> login(
    String scheme,
    String secret,
    Map<String, dynamic>? cred,
  ) async {
    final packet = _packets.generate(packet_types.Login, null);
    final data = packet.data as LoginPacketData;
    data.scheme = scheme;
    data.secret = secret;
    data.cred = cred == null ? null : [cred];
    packet.data = data;

    final ctrl = await _gateway.send(packet) as CtrlMessage;
    _auth.onLoginSuccessful(ctrl);
    return ctrl;
  }

  bool isMe(String userId) => _auth.userId == userId;
}
