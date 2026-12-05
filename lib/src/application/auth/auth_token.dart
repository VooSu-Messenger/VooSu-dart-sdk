class AuthToken {
  // Токен аутентификации
  final String token;

  // Дата истечения токена аутентификации
  final DateTime expires;

  AuthToken(this.token, this.expires);
}

class OnLoginData {
  // Код ответа
  final int code;

  // Текст ответа
  final String text;

  OnLoginData(
    this.code,
    this.text,
  );
}
