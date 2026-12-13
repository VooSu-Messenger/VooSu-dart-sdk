import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/core/utils/protocol_response.dart';
import 'package:voosu_sdk/src/domain/media/download_resume.dart';
import 'package:voosu_sdk/src/domain/media/media_exception.dart';
import 'package:voosu_sdk/src/domain/media/upload_progress.dart';
import 'package:voosu_sdk/src/domain/media/uploaded_file.dart';
import 'package:voosu_sdk/src/protocol/binary/media_frames.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/protocol/outgoing/up_packet_data.dart';
import 'package:voosu_sdk/src/transport/connection.dart';

// Загрузка и скачивание файлов поверх WebSocket: {up init/status/done/get} в JSON, части файла - binary-кадрами VUUP (вверх) и VUDP (вниз)
class MediaService {
  MediaService({
    required this._protocol,
    required this._connection,
    required this._packets,
    required this._config,
    required this._logger,
  }) {
    // Ack части приходит как {ctrl} без id - FutureManager его не видит
    _protocol.onPartAck = onPartAck;
  }

  final ClientService _protocol;
  final ConnectionService _connection;
  final PacketGenerator _packets;
  final ConfigService _config;
  final LoggerService _logger;

  // Размер части по умолчанию, если сервер не сообщил maxPartSize
  static const int _fallbackPartSize = 524288;

  // Верхняя граница размера части, которую просим у сервера
  static const int _preferredPartSize = 262144;

  // Параллелизм по умолчанию
  static const int _fallbackParallelParts = 4;

  // Сколько раз пробуем отправить/получить одну часть
  static const int _maxPartAttempts = 3;

  // Ожидающие ack загрузки частей: "$uploadId:$part"
  final Map<String, Completer<void>> _partAcks = {};

  // Ожидающие VUDP-кадры: "$fileId:$part"
  final Map<String, Completer<Uint8List>> _pendingDownloads = {};

  // ---------------------------------------------------------------------------
  // Входящие события
  // ---------------------------------------------------------------------------

  // Ack binary-части: {ctrl} params {what:'part', uploadId, part}
  void onPartAck(CtrlMessage ctrl) {
    final params = ctrl.params;
    if (params is! Map) {
      return;
    }

    final uploadId = params['uploadId'];
    final part = params['part'];
    if (uploadId == null || part is! num) {
      // Сервер не смог даже разобрать фрейм - ack не к чему привязать, сработает таймаут
      _logger.warn('ack части без uploadId/part (code ${ctrl.code})');
      return;
    }

    final completer = _partAcks.remove('$uploadId:${part.toInt()}');
    if (completer == null || completer.isCompleted) {
      return;
    }

    final code = ctrl.code ?? 0;
    if (code >= 200 && code < 300) {
      completer.complete();
    } else {
      completer.completeError(
        MediaException(
          ctrl.text ?? 'часть $part отклонена сервером',
          code: code,
        ),
      );
    }
  }

  // Binary-кадр от сервера. Сейчас интересует только VUDP (часть скачиваемого файла)
  void handleBinary(Uint8List data) {
    if (data.length < 4 ||
        data[0] != vudpMagic[0] ||
        data[1] != vudpMagic[1] ||
        data[2] != vudpMagic[2] ||
        data[3] != vudpMagic[3]) {
      _logger.warn('неизвестный binary-кадр (${data.length} байт)');
      return;
    }

    final VudpFrame frame;
    try {
      frame = decodeVudp(data);
    } on FormatException catch (e) {
      _logger.error('некорректный VUDP: ${e.message}');
      return;
    }

    final completer = _pendingDownloads.remove(
      '${frame.fileId}:${frame.partIndex}',
    );
    if (completer != null && !completer.isCompleted) {
      completer.complete(frame.payload);
    }
  }

  // Соединение оборвано: все ожидающие части отклоняем.
  // Вызывающий может повторить uploadFile с тем же fingerprint - сервер вернёт received
  void handleDisconnect() {
    final error = const MediaException('соединение закрыто');
    final acks = _partAcks.values.toList();
    _partAcks.clear();
    for (final c in acks) {
      if (!c.isCompleted) {
        c.completeError(error);
      }
    }

    final downloads = _pendingDownloads.values.toList();
    _pendingDownloads.clear();
    for (final c in downloads) {
      if (!c.isCompleted) {
        c.completeError(error);
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Upload
  // ---------------------------------------------------------------------------

  // Загрузить файл: init -> недостающие части (параллельно) -> done.
  // Если [fingerprint] не задан, считается из размера и CRC32 - так повторный вызов после обрыва продолжит ту же загрузку и дошлёт только недостающие части.
  Future<UploadedFile> uploadFile(
    Uint8List bytes, {
    required String mime,
    String name = '',
    String? fingerprint,
    void Function(UploadProgress)? onProgress,
  }) async {
    if (bytes.isEmpty) {
      throw ArgumentError('пустой файл');
    }

    final cfg = _config.serverConfigurationOrNull;
    final maxSize = cfg?.maxFileUploadSize;
    if (maxSize != null && maxSize > 0 && bytes.length > maxSize) {
      throw MediaException('файл больше лимита $maxSize байт', code: 413);
    }

    final wantedPartSize = min(
      cfg?.maxPartSize ?? _fallbackPartSize,
      _preferredPartSize,
    );
    final parallel = (cfg?.maxParallelParts ?? _fallbackParallelParts).clamp(
      1,
      32,
    );

    final fp = (fingerprint != null && fingerprint.isNotEmpty)
        ? fingerprint
        : '${bytes.length}:${crc32(bytes).toRadixString(16)}';

    // 1. init
    final initParams = await _request(
      (d) => d
        ..what = 'init'
        ..size = bytes.length
        ..mime = mime
        ..name = name.isEmpty ? null : name
        ..partSize = wantedPartSize
        ..fingerprint = fp,
    );

    final uploadId = (initParams['uploadId'] ?? '').toString();
    final partSize = (initParams['partSize'] as num?)?.toInt() ?? 0;
    final partCount = (initParams['partCount'] as num?)?.toInt() ?? 0;
    if (uploadId.isEmpty || partSize <= 0 || partCount <= 0) {
      throw const MediaException('некорректный ответ {up init}');
    }

    final expectedParts = (bytes.length + partSize - 1) ~/ partSize;
    if (expectedParts != partCount) {
      throw MediaException(
        'сервер вернул partCount=$partCount, ожидалось $expectedParts',
      );
    }

    final received = _parseReceived(initParams['received'], partCount);

    // 2. недостающие части
    final missing = <int>[
      for (var i = 0; i < partCount; i++)
        if (!received[i]) i,
    ];

    var bytesDone = 0;
    var partsDone = 0;
    for (var i = 0; i < partCount; i++) {
      if (received[i]) {
        bytesDone += _partLength(i, partSize, bytes.length);
        partsDone++;
      }
    }

    void report() {
      onProgress?.call(
        UploadProgress(
          bytesSent: bytesDone,
          bytesTotal: bytes.length,
          partsDone: partsDone,
          partCount: partCount,
        ),
      );
    }

    report();

    var next = 0;
    Object? firstError;
    StackTrace? firstStack;

    Future<void> worker() async {
      while (firstError == null && next < missing.length) {
        final index = missing[next++];
        final start = index * partSize;
        final end = min(start + partSize, bytes.length);
        try {
          await _sendPart(
            uploadId,
            index,
            Uint8List.sublistView(bytes, start, end),
          );
          bytesDone += end - start;
          partsDone++;
          report();
        } catch (e, s) {
          firstError ??= e;
          firstStack ??= s;
        }
      }
    }

    if (missing.isNotEmpty) {
      await Future.wait([
        for (var w = 0; w < min(parallel, missing.length); w++) worker(),
      ]);
    }

    final error = firstError;
    if (error != null) {
      Error.throwWithStackTrace(error, firstStack ?? StackTrace.current);
    }

    // 3. done
    final doneParams = await _request(
      (d) => d
        ..what = 'done'
        ..uploadId = uploadId,
    );
    return UploadedFile.fromWire(doneParams);
  }

  // Запросить у сервера, какие части загрузки уже приняты ({up status})
  Future<List<bool>> uploadStatus(String uploadId) async {
    final params = await _request(
      (d) => d
        ..what = 'status'
        ..uploadId = uploadId,
    );
    final received = params['received'];
    final list = received is List ? received : const [];
    return _parseReceived(list, list.length);
  }

  // Отправить одну часть и дождаться ack; при сбое повтор с backoff
  Future<void> _sendPart(String uploadId, int index, Uint8List payload) async {
    final frame = encodeVuup(uploadId, index, payload);
    final timeout = Duration(
      milliseconds: _config.appSettings.expireFuturesTimeout,
    );

    Object? lastError;
    for (var attempt = 0; attempt < _maxPartAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 200 << attempt));
      }

      final key = '$uploadId:$index';
      final completer = Completer<void>();
      completer.future.ignore();
      _partAcks[key] = completer;
      try {
        _connection.sendBinary(frame);
        await completer.future.timeout(timeout);
        return;
      } catch (e) {
        lastError = e;
        if (identical(_partAcks[key], completer)) {
          _partAcks.remove(key);
        }

        if (!_isRetryable(e)) {
          rethrow;
        }

        _logger.warn('часть $index (попытка ${attempt + 1}): $e');

        // Ack мог потеряться, хотя часть принята - уточняем через status
        if (e is TimeoutException && await _isPartReceived(uploadId, index)) {
          return;
        }
      }
    }

    throw lastError ??
        MediaException('не удалось отправить часть $index', code: 504);
  }

  Future<bool> _isPartReceived(String uploadId, int index) async {
    try {
      final received = await uploadStatus(uploadId);
      return index < received.length && received[index];
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // Download
  // ---------------------------------------------------------------------------

  // Скачать файл целиком: часть за частью {up get} + VUDP.
  // [resume] - уже полученное начало файла: части до resume.nextPart не запрашиваются.
  // Если сервер вернул другой partSize, resume игнорируется и файл качается с нуля.
  // [onPart] - после каждой принятой части (для .part-файла в приложении).
  Future<Uint8List> downloadFile(
    String fileId, {
    void Function(UploadProgress)? onProgress,
    DownloadResume? resume,
    void Function(DownloadCheckpoint)? onPart,
  }) async {
    if (fileId.isEmpty) {
      throw ArgumentError('пустой fileId');
    }

    final canResume = resume != null && resume.isValid;
    var startPart = canResume ? resume.nextPart : 0;
    var first = await _getPart(
      fileId,
      startPart,
      canResume ? resume.partSize : null,
    );
    if (canResume && first.partSize != resume.partSize) {
      // Сервер выбрал другой размер части - хвост от старого размера не подходит
      startPart = 0;
      first = await _getPart(fileId, 0, null);
    }

    final size = first.size;
    final partSize = first.partSize;
    final partCount = first.partCount;
    if (size < 0 || partSize <= 0 || partCount <= 0) {
      throw const MediaException('некорректный ответ {up get}');
    }

    final out = BytesBuilder(copy: false);
    var received = 0;
    if (startPart > 0) {
      out.add(resume!.bytes);
      received = resume.bytes.length;
    }

    void accept(int index, Uint8List payload) {
      out.add(payload);
      received += payload.length;
      onPart?.call(
        DownloadCheckpoint(
          partIndex: index,
          partSize: partSize,
          partCount: partCount,
          size: size,
          payload: payload,
        ),
      );
      onProgress?.call(
        UploadProgress(
          bytesSent: received,
          bytesTotal: size,
          partsDone: index + 1,
          partCount: partCount,
        ),
      );
    }

    accept(startPart, first.payload);
    for (var i = startPart + 1; i < partCount; i++) {
      final part = await _getPart(fileId, i, partSize);
      accept(i, part.payload);
    }

    if (received != size) {
      throw MediaException('получено $received байт из $size');
    }

    return out.takeBytes();
  }

  // Одна часть: ctrl + VUDP.
  // Completer регистрируется до отправки - кадр может прийти раньше ctrl
  Future<_DownloadedPart> _getPart(
    String fileId,
    int index,
    int? partSize,
  ) async {
    final timeout = Duration(
      milliseconds: _config.appSettings.expireFuturesTimeout,
    );
    final key = '$fileId:$index';

    Object? lastError;
    for (var attempt = 0; attempt < _maxPartAttempts; attempt++) {
      if (attempt > 0) {
        await Future<void>.delayed(Duration(milliseconds: 200 << attempt));
      }

      final completer = Completer<Uint8List>();
      completer.future.ignore();
      _pendingDownloads[key] = completer;
      try {
        final params = await _request(
          (d) => d
            ..what = 'get'
            ..fileId = fileId
            ..part = index
            ..partSize = partSize,
        );
        final payload = await completer.future.timeout(timeout);
        return _DownloadedPart(
          payload: payload,
          size: (params['size'] as num?)?.toInt() ?? -1,
          partSize: (params['partSize'] as num?)?.toInt() ?? 0,
          partCount: (params['partCount'] as num?)?.toInt() ?? 0,
        );
      } catch (e) {
        lastError = e;
        if (identical(_pendingDownloads[key], completer)) {
          _pendingDownloads.remove(key);
        }

        if (!_isRetryable(e)) {
          rethrow;
        }

        _logger.warn('скачивание части $index (попытка ${attempt + 1}): $e');
      }
    }

    throw lastError ??
        MediaException('не удалось получить часть $index', code: 504);
  }

  // ---------------------------------------------------------------------------
  // Общее
  // ---------------------------------------------------------------------------

  // Отправить {up ...} и вернуть params успешного {ctrl}
  Future<Map<dynamic, dynamic>> _request(
    void Function(UpPacketData data) fill,
  ) async {
    final packet = _packets.generate(packet_types.Up, null);
    fill(packet.data as UpPacketData);

    final response = await _protocol.sendPacket(packet);
    final ctrl = ProtocolResponse.asCtrl(response);
    final code = ctrl.code ?? 0;
    if (code < 200 || code >= 300) {
      throw MediaException(ctrl.text ?? 'ошибка {up} ($code)', code: code);
    }

    final params = ctrl.params;
    return params is Map ? params : const {};
  }

  // Повторять имеет смысл при таймауте и ошибках сервера/битой части; разрыв соединения и отказы (403/404 и т.п.) - нет
  bool _isRetryable(Object error) {
    if (error is TimeoutException) {
      return true;
    }

    if (error is MediaException) {
      final code = error.code;
      return code != null && (code == 400 || code >= 500);
    }

    return false;
  }

  List<bool> _parseReceived(dynamic raw, int partCount) {
    final out = List<bool>.filled(partCount, false);
    if (raw is List) {
      for (var i = 0; i < partCount && i < raw.length; i++) {
        out[i] = raw[i] == true;
      }
    }

    return out;
  }

  int _partLength(int index, int partSize, int total) {
    final start = index * partSize;
    return min(partSize, total - start);
  }
}

// Скачанная часть вместе с метаданными из ctrl
class _DownloadedPart {
  final Uint8List payload;
  final int size;
  final int partSize;
  final int partCount;

  const _DownloadedPart({
    required this.payload,
    required this.size,
    required this.partSize,
    required this.partCount,
  });
}
