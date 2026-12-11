import 'dart:async';
import 'dart:typed_data';

import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/protocol/shared/connection_options.dart';
import 'package:rxdart/rxdart.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:web_socket_channel/web_socket_channel.dart';

// WebSocket-транспорт поверх [WebSocketChannel] - один код для VM, mobile, desktop и web
class ConnectionService {
  final ConnectionOptions _options;

  WebSocketChannel? _channel;
  StreamSubscription? _subscription;

  final PublishSubject<dynamic> onOpen = PublishSubject<dynamic>();
  final PublishSubject<void> onDisconnect = PublishSubject<void>();
  final PublishSubject<String> onMessage = PublishSubject<String>();

  // Входящие binary-кадры (VUDP и др.)
  final PublishSubject<Uint8List> onBinary = PublishSubject<Uint8List>();

  final LoggerService _loggerService;

  bool _connected = false;
  bool _connecting = false;
  bool _disconnecting = false;

  static const Duration _connectTimeout = Duration(milliseconds: 5000);

  ConnectionService(this._options, this._loggerService);

  bool get isConnected => _connected && _channel != null;

  Future<void> connect({String? authToken}) async {
    final url = authToken != null && authToken.isNotEmpty
        ? Tools.makeAuthorizedURL(_options, authToken)
        : Tools.makeBaseURL(_options);
    _loggerService.log('Подключение к $url');
    if (isConnected) {
      _loggerService.warn('Переподключение...');
      await close();
    }

    _disconnecting = false;
    _connecting = true;
    _connected = false;

    WebSocketChannel? channel;
    try {
      channel = WebSocketChannel.connect(Uri.parse(url));
      await channel.ready.timeout(_connectTimeout);

      _channel = channel;
      _connected = true;
      _loggerService.log('Подключено.');
      onOpen.add('Opened');

      await _subscription?.cancel();
      _subscription = channel.stream.listen(
        (message) {
          // Binary-кадры (media: VUDP) идут отдельно от JSON-текста
          if (message is String) {
            onMessage.add(message);
          } else if (message is Uint8List) {
            onBinary.add(message);
          } else if (message is List<int>) {
            onBinary.add(Uint8List.fromList(message));
          } else {
            onMessage.add(message.toString());
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          _loggerService.error('Ошибка websocket: $error');
          final wasConnected = _connected;
          _connected = false;
          _channel = null;
          unawaited(_safeClose(channel));
          if (!_disconnecting && wasConnected) {
            onDisconnect.add(null);
          }
        },
        onDone: () {
          final wasConnected = _connected;
          _connected = false;
          _channel = null;
          if (!_disconnecting && wasConnected) {
            onDisconnect.add(null);
          }
        },
        cancelOnError: true,
      );
    } catch (error, stackTrace) {
      _connected = false;
      _channel = null;
      await _safeClose(channel);
      _loggerService.error('Не удалось подключиться: $error');
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      _connecting = false;
    }
  }

  void sendText(String str) {
    final channel = _channel;
    if (!isConnected || _connecting || channel == null) {
      throw Exception('Попытка отправки данных без установленного соединения.');
    }

    channel.sink.add(str);
  }

  // Отправить binary-кадр (VUUP и др.)
  void sendBinary(List<int> data) {
    final channel = _channel;
    if (!isConnected || _connecting || channel == null) {
      throw Exception('Попытка отправки данных без установленного соединения.');
    }

    channel.sink.add(data);
  }

  Future<void> close() async {
    if (_disconnecting) {
      return;
    }

    _disconnecting = true;
    _connecting = false;
    _connected = false;

    await _subscription?.cancel();
    _subscription = null;

    final channel = _channel;
    _channel = null;
    try {
      await _safeClose(channel);
    } finally {
      onDisconnect.add(null);
      _disconnecting = false;
    }
  }

  void probe() {
    sendText('1');
  }

  Future<void> _safeClose(WebSocketChannel? channel) async {
    if (channel == null) {
      return;
    }

    try {
      await channel.sink.close(status.normalClosure);
    } catch (_) {
      // Канал мог уже быть закрыт (ошибка connect / onDone)
    }
  }
}
