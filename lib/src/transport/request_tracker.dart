import 'dart:async';

import 'package:voosu_sdk/src/protocol/shared/future_callback.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';

class FutureManager {
  final Map<String, FutureCallback> _pendingFutures = {};
  Timer? _expiredFuturesCheckerTimer;
  final ConfigService _configService;
  final LoggerService _loggerService;

  FutureManager(this._configService, this._loggerService);

  Future<dynamic> makeFuture(String id) {
    final existing = _pendingFutures.remove(id);
    if (existing?.completer != null && !(existing!.completer!.isCompleted)) {
      existing.completer!.completeError(
        Exception('replaced pending request ($id)'),
      );
    }
    final completer = Completer<dynamic>();
    _pendingFutures[id] = FutureCallback(
      completer: completer,
      ts: DateTime.now(),
    );
    return completer.future;
  }

  void execFuture(String? id, int code, dynamic onOK, String? errorText) {
    final callbacks = _pendingFutures.remove(id);
    if (callbacks == null) {
      return;
    }

    // Ctrl всегда возвращаем вызывающему; мапит code -> текст.
    if (onOK != null) {
      callbacks.completer?.complete(onOK);
      return;
    }

    callbacks.completer?.completeError(Exception(errorText ?? 'error ($code)'));
  }

  void checkExpiredFutures() {
    final exception = Exception('Таймаут (504)');
    final expires = DateTime.now().subtract(
      Duration(milliseconds: _configService.appSettings.expireFuturesTimeout),
    );
    final markForRemoval = <String>[];

    _pendingFutures.forEach((String key, FutureCallback featureCB) {
      final ts = featureCB.ts;
      if (ts != null && ts.isBefore(expires)) {
        _loggerService.error('Истёк Future $key');
        featureCB.completer?.completeError(exception);
        markForRemoval.add(key);
      }
    });

    _pendingFutures.removeWhere((key, value) => markForRemoval.contains(key));
  }

  void startCheckingExpiredFutures() {
    if (_expiredFuturesCheckerTimer?.isActive ?? false) {
      return;
    }

    _expiredFuturesCheckerTimer = Timer.periodic(
      Duration(milliseconds: _configService.appSettings.expireFuturesPeriod),
      (_) => checkExpiredFutures(),
    );
  }

  void rejectAllFutures(int code, String reason) {
    final error = Exception(
      reason.isEmpty ? 'request rejected ($code)' : reason,
    );
    for (final cb in _pendingFutures.values) {
      cb.completer?.completeError(error);
    }

    _pendingFutures.clear();
  }

  void stopCheckingExpiredFutures() {
    _expiredFuturesCheckerTimer?.cancel();
    _expiredFuturesCheckerTimer = null;
  }
}
