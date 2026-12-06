import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/domain/access/def_acs.dart';

class ChatInfo {
  // Дата создания чата
  final DateTime? created;

  // Дата обновления чата
  DateTime? updated;

  // Дата последнего обращения к чату
  final DateTime? touched;

  // статус учётной записи; включается только для чата `me` и только если запрос отправлен сессией с root-аутентификацией
  final String? status;

  // права доступа чата по умолчанию; присутствуют только если у текущего пользователя есть право 'S'
  DefAcs? defacs;

  // Фактические права доступа
  AccessMode? acs;

  // Выданный сервером id последнего сообщения {data}
  final int? seq;

  // Id сообщения, которое пользователь через {note} считает прочитанным, необязательно
  final int? read;

  // Аналогично 'read', но для получения (received), необязательно
  final int? recv;

  // если часть сообщений была удалена - наибольший ID удалённого сообщения, необязательно
  final int? clear;

  // Данные приложения, доступные всем подписчикам чата
  dynamic public;

  // Данные приложения, доступные только текущему пользователю
  dynamic private;

  bool? noForwarding;

  ChatInfo({
    this.created,
    this.updated,
    this.status,
    this.defacs,
    this.acs,
    this.seq,
    this.read,
    this.recv,
    this.clear,
    this.public,
    this.private,
    this.noForwarding,
    this.touched,
  });

  Map<String, dynamic> toJson() {
    return {
      'created': created?.toIso8601String(),
      'updated': updated?.toIso8601String(),
      'touched': touched?.toIso8601String(),
      'status': status,
      'defacs': defacs?.toJson(),
      'acs': acs?.jsonHelper(),
      'seq': seq,
      'read': read,
      'recv': recv,
      'clear': clear,
      'public': public,
      'private': private,
    };
  }

  // Создать новый экземпляр из полученного сообщения
  static ChatInfo fromMessage(Map<String, dynamic> msg) {
    return ChatInfo(
      created: msg['created'] != null
          ? DateTime.tryParse(msg['created'])
          : DateTime.now(),
      updated: msg['updated'] != null
          ? DateTime.tryParse(msg['updated'])
          : DateTime.now(),
      acs: msg['acs'] != null ? AccessMode(msg['acs']) : null,
      public: msg['public'],
      private: msg['private'],
      status: msg['status'],
      defacs: msg['defacs'] != null ? DefAcs.fromMessage(msg['defacs']) : null,
      seq: msg['seq'],
      read: msg['read'],
      recv: msg['recv'],
      clear: msg['clear'],
      noForwarding: msg['noForwarding'],
      touched: msg['touched'] != null
          ? DateTime.tryParse(msg['touched'])
          : null,
    );
  }
}
