// Структура данных, описывающая учётные данные (credential)
class Credential {
  // Способ проверки
  final String? meth;

  // Значение для проверки (например, email или номер телефона)
  final String? val;

  // Ответ на проверку
  final String? resp;

  // Признак завершения проверки
  bool? done;

  // Параметры проверки
  final Map<String, dynamic>? params;

  // Создать новый экземпляр Credential
  Credential({this.meth, this.val, this.resp, this.params, this.done});

  static Credential fromMessage(Map<String, dynamic> msg) {
    return Credential(
      meth: msg['meth'],
      val: msg['val'],
      done: msg['done'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'meth': meth,
      'val': val,
      'resp': resp,
      'done': done,
      'params': params,
    };
  }
}
