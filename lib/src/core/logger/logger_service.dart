import 'package:voosu_sdk/src/core/config/config_service.dart';

class LoggerService {
  final ConfigService _configService;

  LoggerService(this._configService);

  void error(String value) {
    if (_configService.loggerEnabled == true) {
      print('ОШИБКА: $value');
    }
  }

  void log(String value) {
    if (_configService.loggerEnabled == true) {
      print('ЛОГ: $value');
    }
  }

  void warn(String value) {
    if (_configService.loggerEnabled == true) {
      print('ПРЕДУПРЕЖДЕНИЕ: $value');
    }
  }
}
