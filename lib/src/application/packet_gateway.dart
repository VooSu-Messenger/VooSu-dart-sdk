import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/protocol/protocol_codec.dart';
import 'package:voosu_sdk/src/transport/connection.dart';
import 'package:voosu_sdk/src/transport/request_tracker.dart';

// Отправка исходящих пакетов и маршрутизация входящих push-сообщений в domain
class PacketGateway {
  PacketGateway({
    required this._connection,
    required this._futures,
    required this._logger,
    required this._config,
    required this._cache,
  });

  final ConnectionService _connection;
  final FutureManager _futures;
  final LoggerService _logger;
  final ConfigService _config;
  final CacheManager _cache;
  final ProtocolCodec _codec = const ProtocolCodec();

  // Обработчик ack binary-части ({ctrl} params.what == 'part'), задаётся MediaService
  void Function(CtrlMessage ctrl)? onPartAck;

  Future<dynamic> send(Packet pkt) {
    var future = Future<dynamic>.value(null);

    if (pkt.id != null) {
      future = _futures.makeFuture(pkt.id ?? '');
    }

    if (pkt.name == packet_types.Pub && pkt.data is PubPacketData) {
      final pub = pkt.data as PubPacketData;
      pub.content = _config.e2e.seal(pub.topic, pub.content);
    }

    final frame = _codec.encodePacket(pkt);
    try {
      _connection.sendBinary(frame);
      _logger.log('исх: VMSG ${pkt.name} len=${frame.length}');
    } catch (e) {
      if (pkt.id != null) {
        _logger.error(e.toString());
        _futures.execFuture(
          pkt.id,
          _config.appSettings.networkError,
          null,
          'Error',
        );
      } else {
        rethrow;
      }
    }

    return future;
  }

  void handleCtrlMessage(CtrlMessage? ctrl) {
    if (ctrl == null) {
      return;
    }

    // Ack binary-части приходит без id (params.what == 'part') - в FutureManager не идёт
    final params = ctrl.params;
    if (params is Map && params['what'] == 'part') {
      onPartAck?.call(ctrl);
    }

    final code = ctrl.code;
    if (ctrl.id != null && ctrl.id != '' && code != null) {
      _futures.execFuture(ctrl.id, code, ctrl, null);
    }

    if (ctrl.code == 205) {
      final topic = _cache.get('topic', ctrl.topic ?? '');
      topic?.resetSubscription();
    }

    if (ctrl.params != null && ctrl.params['what'] == 'data') {
      final topic = _cache.get('topic', ctrl.topic ?? '');
      if (topic != null) {
        topic.allMessagesReceived(ctrl.params['count'] ?? 0);
      }
    }
  }

  void handleMetaMessage(MetaMessage? meta) {
    if (meta == null) {
      return;
    }

    final topic = _cache.get('topic', meta.topic ?? '');
    topic?.routeMeta(meta);

    if (meta.id != null) {
      _futures.execFuture(meta.id, 200, meta, 'META');
    }
  }

  void handleDataMessage(DataMessage? data) {
    if (data == null) {
      return;
    }

    final opened = DataMessage(
      topic: data.topic,
      from: data.from,
      head: data.head,
      ts: data.ts,
      seq: data.seq,
      content: _config.e2e.open(data.topic, data.content),
      noForwarding: data.noForwarding,
      hi: data.hi,
    );
    final topic = _cache.get('topic', opened.topic ?? '');
    topic?.routeData(opened);
  }

  void handlePresMessage(PresMessage? pres) {
    if (pres == null) {
      return;
    }

    final topic = pres.topic != null
        ? _cache.get('topic', pres.topic ?? '')
        : null;
    topic?.routePres(pres);
  }

  void handleInfoMessage(InfoMessage? info) {
    if (info == null) {
      return;
    }

    final topic = _cache.get('topic', info.topic ?? '');
    topic?.routeInfo(info);
  }
}
