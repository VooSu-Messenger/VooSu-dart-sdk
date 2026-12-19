import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:rxdart/rxdart.dart';

import 'package:voosu_sdk/src/core/client_scope.dart';
import 'package:voosu_sdk/src/protocol/binary/vmsg.dart' as vmsg;
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;
import 'package:voosu_sdk/src/protocol/shared/server_configuration.dart';
import 'package:voosu_sdk/src/domain/client_update.dart';
import 'package:voosu_sdk/src/protocol/shared/connection_options.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/application/auth/auth_token.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/domain/chat/del_range.dart';
import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/transport/connection.dart';
import 'package:voosu_sdk/src/transport/request_tracker.dart';
import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/application/media_service.dart';
import 'package:voosu_sdk/src/domain/media/message_content.dart';
import 'package:voosu_sdk/src/domain/media/download_resume.dart';
import 'package:voosu_sdk/src/domain/media/upload_progress.dart';
import 'package:voosu_sdk/src/domain/media/uploaded_file.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/domain/chat/search.dart';
import 'package:voosu_sdk/src/domain/chat/me.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
export 'package:voosu_sdk/src/protocol/shared/server_configuration.dart';
export 'package:voosu_sdk/src/domain/client_update.dart';
export 'package:voosu_sdk/src/domain/e2e/e2e_box.dart';
export 'package:voosu_sdk/src/protocol/shared/connection_options.dart';
export 'package:voosu_sdk/src/domain/chat/delete_transaction.dart';
export 'package:voosu_sdk/src/domain/chat/dialog.dart';
export 'package:voosu_sdk/src/domain/chat/dialog_prefs.dart';
export 'package:voosu_sdk/src/domain/chat/chat_info.dart';
export 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
export 'package:voosu_sdk/src/domain/chat/message_status.dart' hide NONE, READ;
export 'package:voosu_sdk/src/domain/chat/contact_update.dart';
export 'package:voosu_sdk/src/application/auth/auth_token.dart';
export 'package:voosu_sdk/src/domain/chat/credential.dart';
export 'package:voosu_sdk/src/domain/chat/set_params.dart';
export 'package:voosu_sdk/src/domain/builders/meta_get_builder.dart';
export 'package:voosu_sdk/src/domain/chat/del_range.dart';
export 'package:voosu_sdk/src/domain/builders/get_query.dart';
export 'package:voosu_sdk/src/domain/access/access_mode.dart';
export 'package:voosu_sdk/src/domain/chat/message.dart';
export 'package:voosu_sdk/src/domain/chat/search.dart';
export 'package:voosu_sdk/src/domain/chat/me.dart';
export 'package:voosu_sdk/src/domain/chat/chat.dart';
export 'package:voosu_sdk/src/domain/media/uploaded_file.dart';
export 'package:voosu_sdk/src/domain/media/upload_progress.dart';
export 'package:voosu_sdk/src/domain/media/download_resume.dart';
export 'package:voosu_sdk/src/domain/media/message_content.dart';
export 'package:voosu_sdk/src/domain/media/media_exception.dart';
export 'package:voosu_sdk/src/core/utils/public_fields.dart';

// Предоставляет простой интерфейс для взаимодействия с сервером VooSU через websocket
class VooSuSdk {
  late final ClientScope _scope;

  AuthService get _authService => _scope.auth;
  CacheManager get _cacheManager => _scope.cache;
  ConfigService get _configService => _scope.config;
  ClientService get _protocol => _scope.protocol;
  FutureManager get _futureManager => _scope.futures;
  LoggerService get _loggerService => _scope.logger;
  ConnectionService get _connectionService => _scope.connection;
  MediaService get _media => _scope.media;

  // Подписка `onBinary` (VMSG + VUDP)
  StreamSubscription? _onBinarySubscription;

  // Подписка `onConnected`, сохраняется, чтобы отписаться позже
  StreamSubscription? _onConnectedSubscription;

  // Подписка `onDisconnect`, сохраняется, чтобы отписаться позже
  StreamSubscription? _onDisconnectedSubscription;

  // Событие `onConnected` сработает при открытии соединения
  PublishSubject<void> onConnected = PublishSubject<void>();

  // Событие `onDisconnect` сработает при закрытии соединения
  PublishSubject<void> onDisconnect = PublishSubject<void>();

  // Сессия истекла: сервер вернул 401 при активной авторизации
  PublishSubject<void> onUnauthorized = PublishSubject<void>();

  // Событие `onNetworkProbe` сработает при получении пакета сетевого зонда
  PublishSubject<void> onNetworkProbe = PublishSubject<void>();

  // Событие `onMessage` сработает при получении сообщения
  PublishSubject<ServerMessage> onMessage = PublishSubject<ServerMessage>();

  // Событие `onRawMessage` сработает при получении сообщения, значением будет json
  PublishSubject<String> onRawMessage = PublishSubject<String>();

  // Создаёт экземпляр VooSuSdk для взаимодействия с сервером VooSU через websocket
  //
  // `appName` - имя клиента
  // `options` - конфигурация соединения и api-ключ
  // `loggerEnabled` передайте `true`, если хотите включить логгер
  VooSuSdk(
    String appName,
    ConnectionOptions options,
    bool loggerEnabled, {
    required String appVersion,
    required int appBuild,
  }) {
    _scope = ClientScope.create(options, loggerEnabled);
    _configService.appName = appName;
    _configService.appVersion = appVersion;
    _configService.appBuild = appBuild;
    _doSubscriptions();
  }

  // Подписаться на нужные события, например соединение
  void _doSubscriptions() {
    _protocol.onUnauthorized ??= () {
      if (!onUnauthorized.isClosed) {
        onUnauthorized.add(null);
      }
    };

    _onBinarySubscription ??= _connectionService.onBinary.listen((data) {
      _onBinaryFrame(data);
    });

    _onConnectedSubscription ??= _connectionService.onOpen.listen((_) {
      // После disconnect таймер гасится stopCheckingExpiredFutures - нужно запустить снова
      _futureManager.startCheckingExpiredFutures();
      _futureManager.checkExpiredFutures();
      onConnected.add(null);
    });

    _onDisconnectedSubscription ??= _connectionService.onDisconnect.listen((_) {
      _onConnectionDisconnect();
    });

    _futureManager.startCheckingExpiredFutures();
  }

  // Сброс in-flight запросов и локальных подписок на чаты.
  // Слушатели ConnectionService не отменяем: onMessage/onOpen - PublishSubject и остаются валидны после reconnect.
  void _onConnectionDisconnect() {
    _futureManager.stopCheckingExpiredFutures();
    _futureManager.rejectAllFutures(0, 'disconnect');
    _media.handleDisconnect();
    _cacheManager.forEachChat((topic) => topic.resetSubscription());
    onDisconnect.add(null);
  }

  void _onBinaryFrame(Uint8List data) {
    if (vmsg.isVmsg(data)) {
      try {
        final decoded = vmsg.decodeVmsg(data);
        if (decoded.kind == vmsg.kindPing) {
          onNetworkProbe.add(null);
          return;
        }
        _loggerService.log('вх: VMSG kind=${decoded.kind} len=${data.length}');
        final message = vmsg.decodeServerMessage(data);
        if (message == null) {
          _loggerService.error('не удалось разобрать VMSG');
          return;
        }
        onMessage.add(message);
        _scope.router.route(message);
      } catch (e) {
        _loggerService.error('VMSG: $e');
      }
      return;
    }
    _media.handleBinary(data);
  }

  // Получить версию приложения
  String get version {
    return _configService.appVersion;
  }

  // Открыть анонимный WS и отправить {hi}.
  // Сессия - через [authenticateWithToken] / login.
  Future connect() async {
    _doSubscriptions();
    await _connectionService.connect();
    return hello().timeout(
      const Duration(seconds: 8),
      onTimeout: () => throw TimeoutException('hello timeout'),
    );
  }

  // `{login} scheme=token`.
  // 401 до первой авторизации - просто ctrl; после - [onUnauthorized].
  Future<CtrlMessage> authenticateWithToken(
    String token, [
    Map<String, dynamic>? cred,
  ]) {
    return checkAuthenticationToken(token, cred);
  }

  // Закрыть текущее соединение
  Future<void> close() {
    return _connectionService.close();
  }

  // Сброс локального состояния после logout, чтобы следующий пользователь не увидел чужие диалоги / профиль / результаты поиска
  void clearLocalState() {
    _futureManager.rejectAllFutures(0, 'logout');
    _media.handleDisconnect();
    final topics = <Chat>[];
    _cacheManager.forEachChat(topics.add);
    for (final topic in topics) {
      topic.dropLocalState();
    }
    _cacheManager.clear();
    _authService.clear();
  }

  // Закрыть соединение и очистить локальные данные сессии
  Future<void> logout() async {
    try {
      await close();
    } catch (_) {
      // соединение могло уже быть закрыто
    } finally {
      clearLocalState();
    }
  }

  // Отправить сообщение сетевого зонда, чтобы убедиться, что соединение живо
  void ping() {
    _connectionService.probe();
  }

  /// Ключ 32 байта на chatId: {pub}`/`{data} content шифруется, сервер не читает
  void setTopicE2eKey(String topic, List<int> key) {
    _configService.e2e.setTopicKey(topic, key);
  }

  void clearTopicE2eKey(String topic) {
    _configService.e2e.clearTopicKey(topic);
  }

  // Открыто ли текущее соединение
  bool get isConnected {
    return _connectionService.isConnected;
  }

  // Указывает, аутентифицирован ли пользователь
  bool get isAuthorized {
    return _authService.isAuthorized;
  }

  // Токен текущего пользователя
  AuthToken? get token => _authService.authToken;

  // Id текущего пользователя (null, если не авторизован)
  String? get userId => _authService.userId;

  // Email последней успешной авторизации.
  String? get authEmail => _authService.lastLogin;

  // Поприветствовать сервер и задать начальную конфигурацию:
  // * User agent
  // * Токен устройства для уведомлений
  // * Язык
  // * Платформа
  Future<CtrlMessage> hello({String? deviceToken}) async {
    CtrlMessage ctrl;
    if (deviceToken != null) {
      ctrl = await _protocol.hello(deviceToken: deviceToken);
    } else {
      ctrl = await _protocol.hello();
    }

    if (ctrl.params != null) {
      _configService.setServerConfiguration(ctrl.params);
    }
    return _rejectIfOutdated(ctrl);
  }

  // Протокольный {login}. Предпочитайте checkAuthenticationCode / checkAuthenticationToken
  Future<CtrlMessage> login(
    String scheme,
    String secret,
    Map<String, dynamic>? cred,
  ) async {
    return _rejectIfOutdated(await _protocol.login(scheme, secret, cred));
  }

  // Token-аутентификация ({login} scheme=token)
  Future<CtrlMessage> checkAuthenticationToken(
    String token, [
    Map<String, dynamic>? cred,
  ]) {
    return login('token', token, cred);
  }

  // Запросить OTP-код на email ({login} scheme=email, secret=base64(email)).
  // Аккаунт создаётся позже при checkAuthenticationCode, если пользователя ещё нет.
  Future<CtrlMessage> setAuthenticationEmailAddress(String email) {
    final normalized = _normalizeEmail(email);
    final secret = base64.encode(utf8.encode(normalized));
    return login('email', secret, null);
  }

  // Подтвердить код и войти или зарегистрироваться (secret=base64(email:code)).
  Future<CtrlMessage> checkAuthenticationCode(String email, String code) async {
    final normalized = _normalizeEmail(email);
    final trimmed = code.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('код обязателен');
    }

    final secret = base64.encode(utf8.encode('$normalized:$trimmed'));
    final ctrl = await login('email', secret, null);
    final ok = (ctrl.code ?? 500) >= 200 && (ctrl.code ?? 500) < 300;
    if (ok && ctrl.params != null && ctrl.params!['token'] != null) {
      _authService.setLastLogin(normalized);
    }

    return ctrl;
  }

  // Смена email (нужна авторизованная сессия): `{login} scheme=changeemail`.
  // Шаг 1 - отправить код на НОВЫЙ адрес (secret=base64(new@mail)).
  Future<CtrlMessage> changeEmailRequest(String newEmail) async {
    return _rejectIfOutdated(await _protocol.changeEmailRequest(newEmail));
  }

  // Шаг 2 - подтвердить код (secret=base64(new@mail:code)); при 200 `params.email`.
  Future<CtrlMessage> changeEmailConfirm(String newEmail, String code) async {
    return _rejectIfOutdated(
      await _protocol.changeEmailConfirm(newEmail, code),
    );
  }

  String _normalizeEmail(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty ||
        !normalized.contains('@') ||
        !normalized.contains('.')) {
      throw ArgumentError('некорректный email');
    }

    return normalized;
  }

  // Открыть чат ({sub})
  Future openChat(String chatId, GetQuery getParams, SetParams setParams) {
    return _protocol.open(chatId, getParams, setParams);
  }

  // Закрыть чат ({leave})
  Future closeChat(String chatId, bool unsubscribe) {
    return _protocol.close(chatId, unsubscribe);
  }

  // Отправить сообщение в чат (create + {pub}).
  // Сервер всегда шлёт {data} echo.
  // `head` - служебные поля ({pub}.head -> {data}.head), напр. reply/edit.
  Future<dynamic> sendMessage(
    String chatId,
    dynamic content, {
    Map<String, dynamic>? head,
  }) {
    return getChat(chatId).sendMessage(content, head: head);
  }

  // Загрузить файл на сервер (части параллельно, с resume по fingerprint).
  // Возвращает [UploadedFile.fileId] для ref в typed content или фото профиля
  Future<UploadedFile> uploadFile(
    Uint8List bytes, {
    required String mime,
    String name = '',
    String? fingerprint,
    void Function(UploadProgress)? onProgress,
  }) {
    return _media.uploadFile(
      bytes,
      mime: mime,
      name: name,
      fingerprint: fingerprint,
      onProgress: onProgress,
    );
  }

  // Скачать файл по id целиком.
  // [resume] - уже полученные части с прошлой попытки; [onPart] - чекпоинт после каждой части
  Future<Uint8List> downloadFile(
    String fileId, {
    void Function(UploadProgress)? onProgress,
    DownloadResume? resume,
    void Function(DownloadCheckpoint)? onPart,
  }) {
    return _media.downloadFile(
      fileId,
      onProgress: onProgress,
      resume: resume,
      onPart: onPart,
    );
  }

  // Загрузить изображение и отправить его в чат как content.image.
  // `meta` - дополнительные поля image (width, height, thumb, ...)
  Future sendPhoto(
    String chatId,
    Uint8List bytes, {
    String mime = 'image/jpeg',
    String name = '',
    Map<String, dynamic>? meta,
    void Function(UploadProgress)? onProgress,
  }) async {
    final file = await uploadFile(
      bytes,
      mime: mime,
      name: name,
      onProgress: onProgress,
    );
    return sendMessage(
      chatId,
      MessageContent.imageFrom(file, extra: meta).toWire(),
    );
  }

  // Загрузить видео и отправить в чат как content.video
  Future sendVideo(
    String chatId,
    Uint8List bytes, {
    String mime = 'video/mp4',
    String name = '',
    Map<String, dynamic>? meta,
    void Function(UploadProgress)? onProgress,
  }) async {
    final file = await uploadFile(
      bytes,
      mime: mime,
      name: name,
      onProgress: onProgress,
    );
    return sendMessage(
      chatId,
      MessageContent.videoFrom(file, extra: meta).toWire(),
    );
  }

  // Загрузить аудио и отправить в чат как content.audio
  Future sendAudio(
    String chatId,
    Uint8List bytes, {
    String mime = 'audio/mpeg',
    String name = '',
    Map<String, dynamic>? meta,
    void Function(UploadProgress)? onProgress,
  }) async {
    final file = await uploadFile(
      bytes,
      mime: mime,
      name: name,
      onProgress: onProgress,
    );
    return sendMessage(
      chatId,
      MessageContent.audioFrom(file, extra: meta).toWire(),
    );
  }

  // Загрузить произвольный файл и отправить в чат как content.file
  Future sendFile(
    String chatId,
    Uint8List bytes, {
    String mime = 'application/octet-stream',
    String name = '',
    Map<String, dynamic>? meta,
    void Function(UploadProgress)? onProgress,
  }) async {
    final file = await uploadFile(
      bytes,
      mime: mime,
      name: name,
      onProgress: onProgress,
    );
    return sendMessage(
      chatId,
      MessageContent.fileFrom(file, extra: meta).toWire(),
    );
  }

  // Задать фото профиля по id загруженного файла (null - убрать).
  // Эквивалент getMe().setPhoto
  Future setPhoto(String? fileId) {
    return getMe().setPhoto(fileId);
  }

  // Фото группы/канала: эквивалент getChat(chatId).setPhoto
  Future setChatPhoto(String chatId, String? fileId) {
    return getChat(chatId).setPhoto(fileId);
  }

  // Запросить метаданные чата
  Future getMeta(String chatId, GetQuery params) {
    return _protocol.getMeta(chatId, params);
  }

  // Обновить метаданные чата
  Future setMeta(String chatId, SetParams params) {
    return _protocol.setMeta(chatId, params);
  }

  // Удалить часть или все сообщения в чате
  Future deleteMessages(String chatId, List<DelRange> ranges, bool hard) {
    return _protocol.deleteMessages(chatId, ranges, hard);
  }

  // Удалить чат целиком. Требуется право Owner
  Future deleteChat(String chatId, bool hard) {
    return _protocol.deleteChat(chatId, hard);
  }

  // Удалить участника чата. Требуется право Share
  Future removeChatMember(String chatId, String userId) {
    return _protocol.removeChatMember(chatId, userId);
  }

  // Удалить учётные данные. Всегда отправляется в чате 'me'
  Future deleteCredential(String method, String value) {
    return _protocol.deleteCredential(method, value);
  }

  // Запросить удаление учётной записи текущего пользователя
  Future deleteAccount(bool hard) async {
    final ctrl = await _protocol.deleteAccount(hard);
    _authService.setUserId(null);
    return ctrl;
  }

  // Уведомить сервер о просмотре/получении сообщений ({note})
  void viewMessages(String chatId, String what, int seq) {
    _protocol.note(chatId, what, seq);
  }

  // Разослать typing ({note} what=kp) - без ожидания {ctrl}
  void sendChatAction(String chatId) {
    unawaited(_protocol.sendChatAction(chatId));
  }

  // Получить чат по id (один экземпляр на id в кэше)
  Chat getChat(String chatId) {
    return _protocol.getChat(chatId)!;
  }

  // Есть ли чат в кэше
  bool isChatCached(String chatId) {
    return _cacheManager.get('topic', chatId) != null;
  }

  // Создать новый групповой чат.
  // Фактическое имя будет назначено сервером
  Chat createGroupChat() {
    return _protocol.createGroupChat();
  }

  // Создать новый канал.
  // Фактическое имя будет назначено сервером
  Chat createChannel() {
    return _protocol.createChannel();
  }

  // Создать новый P2P-чат с заданным собеседником
  Chat createPrivateChat(String peerUserId) {
    return _protocol.createPrivateChat(peerUserId);
  }

  // Получить чат 'me' или создать его в кэше
  Me getMe() {
    return _protocol.getChat(topic_names.TOPIC_ME) as Me;
  }

  // Получить чат 'fnd' (поиск) или создать его в кэше
  Search getSearch() {
    return _protocol.getChat(topic_names.TOPIC_FND) as Search;
  }

  // Проверить, совпадает ли заданный ID пользователя с id текущего пользователя
  bool isMe(String userId) {
    return _protocol.isMe(userId);
  }

  // Вернуть сведения о сервере после успешного {hi}, иначе null
  ServerConfiguration? getServerConfig() {
    return _configService.serverConfigurationOrNull;
  }

  ClientUpdatePolicy updatePolicy() {
    final cfg = _configService.serverConfigurationOrNull;
    if (cfg == null) {
      return ClientUpdatePolicy.current;
    }

    return ClientUpdatePolicy.from(
      clientBuild: _configService.appBuild,
      minBuild: cfg.minBuild,
      latestBuild: cfg.latestBuild,
    );
  }

  CtrlMessage _rejectIfOutdated(CtrlMessage ctrl) {
    if (ctrl.code != 426) {
      return ctrl;
    }

    if (ctrl.params != null) {
      _configService.setServerConfiguration(ctrl.params);
    }

    throw ClientUpdateRequired(updatePolicy());
  }

  // Включить или выключить сервис логирования
  void enableLogger(bool enabled) {
    _configService.loggerEnabled = enabled;
  }

  // Задать язык интерфейса для передачи серверу
  void setHumanLanguage(String language) {
    _configService.humanLanguage = language;
  }

  // Проверить, онлайн ли пользователь в P2P-чате
  bool isUserOnline(String chatId) {
    final me = getMe();
    final cont = me.getDialog(chatId);
    return cont != null && cont.online == true;
  }

  // Права доступа к чату из списка диалогов
  AccessMode? getChatPermissions(String chatId) {
    return getMe().getDialog(chatId)?.acs;
  }
}
