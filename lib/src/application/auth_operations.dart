import 'dart:convert';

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

  // `{login} scheme=changeemail`: сессия уже авторизована, токен/пользователь не меняются, поэтому состояние AuthService не трогаем.
  //
  // Шаг 1: [changeEmailRequest] - код на НОВЫЙ адрес (secret=base64(new@mail)).
  // Шаг 2: [changeEmailConfirm] - secret=base64(new@mail:code); при 200 `params.email` содержит новый адрес.
  Future<CtrlMessage> changeEmailRequest(String newEmail) {
    return _sendChangeEmail(_secret(newEmail, null));
  }

  Future<CtrlMessage> changeEmailConfirm(String newEmail, String code) async {
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('код обязателен');
    }

    final ctrl = await _sendChangeEmail(_secret(newEmail, trimmed));
    final ok = (ctrl.code ?? 500) >= 200 && (ctrl.code ?? 500) < 300;
    if (ok) {
      _auth.setLastLogin(_normalize(newEmail));
    }

    return ctrl;
  }

  static String _normalize(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty ||
        !normalized.contains('@') ||
        !normalized.contains('.')) {
      throw ArgumentError('некорректный email');
    }

    return normalized;
  }

  static String _secret(String email, String? code) {
    final normalized = _normalize(email);
    final raw = code == null ? normalized : '$normalized:$code';
    return base64.encode(utf8.encode(raw));
  }

  Future<CtrlMessage> _sendChangeEmail(String secret) async {
    final packet = _packets.generate(packet_types.Login, null);
    final data = packet.data as LoginPacketData;
    data.scheme = 'changeemail';
    data.secret = secret;
    data.cred = null;
    packet.data = data;

    return await _gateway.send(packet) as CtrlMessage;
  }

  bool isMe(String userId) => _auth.userId == userId;
}
