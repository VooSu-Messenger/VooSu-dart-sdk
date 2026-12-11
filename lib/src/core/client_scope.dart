import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/application/media_service.dart';
import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/core/incoming_router.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/protocol_codec.dart';
import 'package:voosu_sdk/src/protocol/shared/connection_options.dart';
import 'package:voosu_sdk/src/transport/connection.dart';
import 'package:voosu_sdk/src/transport/request_tracker.dart';

// Контейнер зависимостей одного экземпляра
class ClientScope {
  final ConfigService config;
  final LoggerService logger;
  final AuthService auth;
  final ConnectionService connection;
  final FutureManager futures;
  final PacketGenerator packets;
  final CacheManager cache;
  final ClientService protocol;
  final ChatContext topics;
  final ProtocolCodec codec;
  final IncomingMessageRouter router;
  final MediaService media;

  ClientScope._({
    required this.config,
    required this.logger,
    required this.auth,
    required this.connection,
    required this.futures,
    required this.packets,
    required this.cache,
    required this.protocol,
    required this.topics,
    required this.codec,
    required this.router,
    required this.media,
  });

  factory ClientScope.create(ConnectionOptions options, bool loggerEnabled) {
    final config = ConfigService(loggerEnabled);
    final logger = LoggerService(config);
    final auth = AuthService();
    final connection = ConnectionService(options, logger);
    final futures = FutureManager(config, logger);
    final packets = PacketGenerator(config);
    final cache = CacheManager();
    final topics = ChatContext(
      auth: auth,
      cache: cache,
      logger: logger,
      config: config,
      packets: packets,
    );
    final protocol = ClientService(
      connection: connection,
      packets: packets,
      futures: futures,
      logger: logger,
      config: config,
      cache: cache,
      auth: auth,
      topics: topics,
    );
    topics.protocol = protocol;
    final codec = const ProtocolCodec();
    final router = IncomingMessageRouter(protocol);
    final media = MediaService(
      protocol: protocol,
      connection: connection,
      packets: packets,
      config: config,
      logger: logger,
    );

    return ClientScope._(
      config: config,
      logger: logger,
      auth: auth,
      connection: connection,
      futures: futures,
      packets: packets,
      cache: cache,
      protocol: protocol,
      topics: topics,
      codec: codec,
      router: router,
      media: media,
    );
  }
}
