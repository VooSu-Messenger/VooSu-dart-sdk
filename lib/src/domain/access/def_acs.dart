// Права доступа чата по умолчанию
class DefAcs {
  // Доступ по умолчанию для аутентифицированных пользователей
  String auth;

  // Доступ по умолчанию для анонимных пользователей
  String anon;

  DefAcs(this.auth, this.anon);

  static DefAcs fromMessage(Map<String, dynamic> msg) {
    return DefAcs(msg['auth'], msg['anon']);
  }

  Map<String, dynamic> toJson() {
    return {
      'auth': auth,
      'anon': anon,
    };
  }
}
