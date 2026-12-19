import 'package:voosu_sdk/src/domain/e2e/e2e_box.dart';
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
  int appBuild = 0;
  String appName = '';
  final e2e = E2eBox();

  ConfigService(this.loggerEnabled) {
    _appSettings = AppSettings(0xFFFFFFF, 503, 1000, 5000);
    deviceToken = null;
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
      ver: configuration['ver'] as int,
      maxFileUploadSize: configuration['maxFileUploadSize'] as int?,
      maxMessageSize: configuration['maxMessageSize'] as int?,
      maxSubscriberCount: configuration['maxSubscriberCount'] as int?,
      minBuild: configuration['minBuild'] as int,
      latestBuild: configuration['latestBuild'] as int,
      maxPartSize: configuration['maxPartSize'] as int?,
      maxParallelParts: configuration['maxParallelParts'] as int?,
      stagingTtlSeconds: configuration['stagingTtlSeconds'] as int?,
    );
  }
}
