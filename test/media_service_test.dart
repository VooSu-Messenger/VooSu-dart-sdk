import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voosu_sdk/src/protocol/binary/media_frames.dart';
import 'package:voosu_sdk/src/protocol/binary/vmsg.dart';
import 'package:voosu_sdk/voosu_sdk.dart';

// Минимальный media-сервер поверх dart:io WebSocket
class _FakeServer {
  late HttpServer _http;
  final List<WebSocket> sockets = [];

  // Параметры {hi}
  final int maxPartSize = 1024;
  final int maxParallelParts = 3;

  // uploadId -> части
  final Map<String, Map<int, Uint8List>> uploads = {};
  final Map<String, int> sizes = {};
  final Map<String, int> partSizes = {};
  final Map<String, Uint8List> files = {};
  final Map<String, String> fingerprints = {};

  int maxInFlight = 0;
  int inFlight = 0;
  int partsReceived = 0;
  final List<Map<String, dynamic>> upRequests = [];

  // Не отвечать ack на эти части (один раз)
  final Set<int> dropAckOnce = {};

  // Порядок: сначала VUDP, потом ctrl
  bool binaryBeforeCtrl = false;

  String get host => '127.0.0.1:${_http.port}';

  Future<void> start() async {
    _http = await HttpServer.bind('127.0.0.1', 0);
    _http.listen((req) async {
      final ws = await WebSocketTransformer.upgrade(req);
      sockets.add(ws);
      ws.listen((data) => _onData(ws, data));
    });
  }

  Future<void> stop() async {
    for (final s in sockets) {
      await s.close();
    }
    await _http.close(force: true);
  }

  void _ctrl(WebSocket ws, String id, int code, Map<String, dynamic>? params) {
    ws.add(
      encodeVmsg('ctrl', {
        'id': id,
        'code': code,
        'ts': DateTime.now().toUtc().toIso8601String(),
        'params': ?params,
      }),
    );
  }

  Future<void> _onData(WebSocket ws, dynamic data) async {
    if (data is String) {
      return;
    }

    final raw = Uint8List.fromList((data as List).cast<int>());
    if (isVmsg(raw)) {
      final decoded = decodeVmsg(raw);
      if (decoded.kind == kindPing) {
        ws.add(encodePing());
        return;
      }
      if (decoded.kind == kindHi) {
        _ctrl(ws, '${decoded.body['id'] ?? ''}', 200, {
          'ver': 1,
          'minBuild': 1,
          'latestBuild': 1,
          'maxPartSize': maxPartSize,
          'maxParallelParts': maxParallelParts,
          'stagingTtlSeconds': 600,
          'maxFileUploadSize': 1 << 20,
        });
        return;
      }
      if (decoded.kind == kindUp) {
        upRequests.add(decoded.body);
        _onUp(ws, decoded.body);
        return;
      }
      return;
    }
    final frame = decodeVuup(raw);
    inFlight++;
    if (inFlight > maxInFlight) {
      maxInFlight = inFlight;
    }
    // Небольшая задержка, чтобы параллелизм был наблюдаем
    await Future<void>.delayed(const Duration(milliseconds: 20));
    inFlight--;
    partsReceived++;

    final ok = crc32(frame.payload) == frame.crc32;
    if (ok) {
      uploads[frame.uploadId]![frame.partIndex] = frame.payload;
    }
    if (dropAckOnce.remove(frame.partIndex)) {
      return;
    }
    // Ack без id, как на реальном сервере
    _ctrl(ws, '', ok ? 200 : 400, {
      'what': 'part',
      'uploadId': frame.uploadId,
      'part': frame.partIndex,
    });
  }

  void _onUp(WebSocket ws, Map<String, dynamic> up) {
    final id = up['id'] as String;
    switch (up['what']) {
      case 'init':
        final fp = up['fingerprint'] as String? ?? '';
        var uploadId = fingerprints[fp];
        if (uploadId == null) {
          uploadId = 'u${uploads.length + 1}';
          fingerprints[fp] = uploadId;
          uploads[uploadId] = {};
          sizes[uploadId] = up['size'] as int;
          partSizes[uploadId] = up['partSize'] as int;
        }
        _ctrl(ws, id, 200, _session(uploadId));
      case 'status':
        _ctrl(ws, id, 200, _session(up['uploadId']));
      case 'done':
        final uid = up['uploadId'] as String;
        final partCount = _session(uid)['partCount'] as int;
        final parts = uploads[uid]!;
        if (parts.length != partCount) {
          _ctrl(ws, id, 400, null);
          return;
        }
        final b = BytesBuilder();
        for (var i = 0; i < partCount; i++) {
          b.add(parts[i]!);
        }
        final fileId = 'f$uid';
        files[fileId] = b.takeBytes();
        _ctrl(ws, id, 200, {
          'fileId': fileId,
          'mime': 'image/jpeg',
          'name': 'a.jpg',
          'size': files[fileId]!.length,
        });
      case 'get':
        final fileId = up['fileId'] as String;
        final file = files[fileId];
        if (file == null) {
          _ctrl(ws, id, 404, null);
          return;
        }
        final rawPs = up['partSize'];
        final ps = rawPs is int && rawPs > 0 ? rawPs : maxPartSize;
        final part = (up['part'] as int?) ?? 0;
        final start = part * ps;
        final end = (start + ps).clamp(0, file.length);
        final payload = file.sublist(start, end);
        final frame = encodeVudp(fileId, part, payload);
        void sendCtrl() => _ctrl(ws, id, 200, {
          'fileId': fileId,
          'part': part,
          'size': file.length,
          'partSize': ps,
          'partCount': (file.length + ps - 1) ~/ ps,
          'length': payload.length,
        });
        if (binaryBeforeCtrl) {
          ws.add(frame);
          sendCtrl();
        } else {
          sendCtrl();
          ws.add(frame);
        }
      default:
        _ctrl(ws, id, 400, null);
    }
  }

  Map<String, dynamic> _session(String uploadId) {
    final size = sizes[uploadId]!;
    final ps = partSizes[uploadId]!;
    final count = (size + ps - 1) ~/ ps;
    return {
      'uploadId': uploadId,
      'partSize': ps,
      'partCount': count,
      'received': [
        for (var i = 0; i < count; i++) uploads[uploadId]!.containsKey(i),
      ],
      'expiresAt': DateTime.now().toUtc().toIso8601String(),
    };
  }
}

Uint8List _bytes(int n) =>
    Uint8List.fromList(List.generate(n, (i) => (i * 31 + 7) & 0xFF));

void main() {
  late _FakeServer server;
  late VooSuSdk sdk;

  setUp(() async {
    server = _FakeServer();
    await server.start();
    sdk = VooSuSdk(
      'test',
      ConnectionOptions(server.host, 'key'),
      false,
      appVersion: '1.0.0',
      appBuild: 1,
    );
    await sdk.connect();
  });

  tearDown(() async {
    await sdk.close();
    await server.stop();
  });

  test('hi: разбор maxPartSize / maxParallelParts / stagingTtlSeconds', () {
    final cfg = sdk.getServerConfig()!;
    expect(cfg.maxPartSize, 1024);
    expect(cfg.maxParallelParts, 3);
    expect(cfg.stagingTtlSeconds, 600);
  });

  test('upload: части параллельно, progress, done', () async {
    final data = _bytes(10 * 1024 - 100);
    final progress = <UploadProgress>[];
    final file = await sdk.uploadFile(
      data,
      mime: 'image/jpeg',
      name: 'a.jpg',
      onProgress: progress.add,
    );

    expect(file.fileId, 'fu1');
    expect(server.files[file.fileId], data);
    expect(server.partsReceived, 10);
    expect(server.maxInFlight, inInclusiveRange(2, 3));
    expect(progress.first.bytesSent, 0);
    expect(progress.last.bytesSent, data.length);
    expect(progress.last.partsDone, 10);
    expect(progress.last.partCount, 10);

    final init = server.upRequests.first;
    expect(init['what'], 'init');
    expect(init['size'], data.length);
    expect(init['partSize'], 1024);
    expect(init['mime'], 'image/jpeg');
  });

  test('upload: resume - досылаются только недостающие части', () async {
    final data = _bytes(5 * 1024);
    // Часть 0 и 2 уже на сервере (как будто после обрыва)
    final fp = '${data.length}:${crc32(data).toRadixString(16)}';
    server.fingerprints[fp] = 'u1';
    server.uploads['u1'] = {
      0: data.sublist(0, 1024),
      2: data.sublist(2048, 3072),
    };
    server.sizes['u1'] = data.length;
    server.partSizes['u1'] = 1024;

    final file = await sdk.uploadFile(data, mime: 'image/png');
    expect(server.partsReceived, 3);
    expect(server.files[file.fileId], data);
  });

  test('upload: потерянный ack - status подтверждает часть', () async {
    final data = _bytes(3 * 1024);
    server.dropAckOnce.add(1);
    final file = await sdk.uploadFile(data, mime: 'image/png');
    expect(server.files[file.fileId], data);
    expect(server.upRequests.where((r) => r['what'] == 'status'), isNotEmpty);
  });

  test('download: ctrl затем VUDP и наоборот', () async {
    final data = _bytes(4 * 1024 + 17);
    final file = await sdk.uploadFile(data, mime: 'image/png');

    final progress = <UploadProgress>[];
    var got = await sdk.downloadFile(file.fileId, onProgress: progress.add);
    expect(got, data);
    expect(progress.last.partCount, 5);
    expect(progress.last.bytesSent, data.length);

    server.binaryBeforeCtrl = true;
    got = await sdk.downloadFile(file.fileId);
    expect(got, data);
  });

  test('download: неизвестный файл -> MediaException 404', () async {
    await expectLater(
      sdk.downloadFile('nope'),
      throwsA(isA<MediaException>().having((e) => e.code, 'code', 404)),
    );
  });

  test('обрыв соединения отклоняет ожидающие части', () async {
    final data = _bytes(8 * 1024);
    server.dropAckOnce.addAll({0, 1, 2});
    final fut = sdk.uploadFile(data, mime: 'image/png');
    final expectation = expectLater(fut, throwsA(isA<MediaException>()));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await sdk.close();
    await expectation;
  });
}
