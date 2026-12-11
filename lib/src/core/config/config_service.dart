import 'package:voosu_sdk/src/protocol/shared/server_configuration.dart';
import 'package:voosu_sdk/src/protocol/shared/app_settings.dart';
import 'package:voosu_sdk/src/platform/runtime_platform.dart';

class ConfigService {
  ServerConfiguration? _serverConfiguration;
  late AppSettings _appSettings;
  String? humanLanguage;
  String? deviceToken;
  bool? loggerEnabled;
  String appVersion = '';
  String appName = '';

  ConfigService(this.loggerEnabled) {
    _appSettings = AppSettings(0xFFFFFFF, 503, 1000, 5000);
    deviceToken = null;
    appVersion = '1.0.0';
    humanLanguage = 'en-US';
  }

  AppSettings get appSettings {
    return _appSettings;
  }

  ServerConfiguration? get serverConfigurationOrNull => _serverConfiguration;

  ServerConfiguration get serverConfiguration {
    final cfg = _serverConfiguration;
    if (cfg == null) {
      throw StateError('конфигурация сервера ещё не получена (нужен {hi})');
    }

    return cfg;
  }

  String get userAgent {
    return '$appName (Dart; $runtimeOperatingSystem); voosu-dart/$appVersion';
  }

  String get platform => runtimePlatformName;

  void setServerConfiguration(Map<String, dynamic> configuration) {
    _serverConfiguration = ServerConfiguration(
      build: configuration['build'],
      maxFileUploadSize: configuration['maxFileUploadSize'],
      maxMessageSize: configuration['maxMessageSize'],
      maxSubscriberCount: configuration['maxSubscriberCount'],
      maxTagCount: configuration['maxTagCount'],
      maxTagLength: configuration['maxTagLength'],
      minTagLength: configuration['minTagLength'],
      ver: configuration['ver'],
      maxPartSize: _asInt(configuration['maxPartSize']),
      maxParallelParts: _asInt(configuration['maxParallelParts']),
      stagingTtlSeconds: _asInt(configuration['stagingTtlSeconds']),
    );
  }

  static int? _asInt(dynamic value) => value is num ? value.toInt() : null;
}
