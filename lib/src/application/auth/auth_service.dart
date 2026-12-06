import 'package:rxdart/rxdart.dart';

import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/application/auth/auth_token.dart';

class AuthService {
  String? _userId;
  String? _lastLogin;
  AuthToken? _authToken;
  bool _authenticated = false;

  PublishSubject<OnLoginData> onLogin = PublishSubject<OnLoginData>();

  bool get isAuthorized {
    return _authenticated;
  }

  AuthToken? get authToken {
    return _authToken;
  }

  String? get userId {
    return _userId;
  }

  String? get lastLogin {
    return _lastLogin;
  }

  void setLastLogin(String lastLogin) {
    _lastLogin = lastLogin;
  }

  void setAuthToken(AuthToken authToken) {
    _authToken = authToken;
  }

  void setUserId(String? userId) {
    _userId = userId;
  }

  void clear() {
    _userId = null;
    _lastLogin = null;
    _authToken = null;
    _authenticated = false;
  }

  void onLoginSuccessful(CtrlMessage? ctrl) {
    if (ctrl == null) {
      return;
    }

    var params = ctrl.params;
    if (params == null || params['user'] == null) {
      return;
    }

    _userId = params['user']?.toString();
    _authenticated = (ctrl.code ?? 0) >= 200 && (ctrl.code ?? 0) < 300;

    if (params['token'] != null && params['expires'] != null) {
      _authToken = AuthToken(
        params['token'],
        DateTime.parse(params['expires']),
      );
    } else {
      _authToken = null;
    }

    final code = ctrl.code;
    if (code != null) {
      onLogin.add(OnLoginData(code, ctrl.text ?? ''));
    }
  }
}
