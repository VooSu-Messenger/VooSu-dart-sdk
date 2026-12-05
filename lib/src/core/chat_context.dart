import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';

// Зависимости доменного слоя Chat
class ChatContext {
  final AuthService auth;
  final CacheManager cache;
  final LoggerService logger;
  final ConfigService config;
  final PacketGenerator packets;

  // Протокольный сервис; привязывается после создания
  ClientService? protocol;

  ChatContext({
    required this.auth,
    required this.cache,
    required this.logger,
    required this.config,
    required this.packets,
    this.protocol,
  });

  ClientService get voosu {
    final service = protocol;
    if (service == null) {
      throw StateError('ChatContext.protocol ещё не привязан');
    }

    return service;
  }
}
