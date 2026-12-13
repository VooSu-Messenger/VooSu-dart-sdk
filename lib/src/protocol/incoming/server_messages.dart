import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/credential.dart';
import 'package:voosu_sdk/src/domain/chat/delete_transaction.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';

class ServerMessage {
  final CtrlMessage? ctrl;
  final MetaMessage? meta;
  final DataMessage? data;
  final PresMessage? pres;
  final InfoMessage? info;

  ServerMessage({this.ctrl, this.meta, this.data, this.pres, this.info});

  static ServerMessage fromMessage(Map<String, dynamic> msg) {
    return ServerMessage(
      ctrl: msg['ctrl'] != null ? CtrlMessage.fromMessage(msg['ctrl']) : null,
      meta: msg['meta'] != null ? MetaMessage.fromMessage(msg['meta']) : null,
      data: msg['data'] != null ? DataMessage.fromMessage(msg['data']) : null,
      pres: msg['pres'] != null ? PresMessage.fromMessage(msg['pres']) : null,
      info: msg['info'] != null ? InfoMessage.fromMessage(msg['info']) : null,
    );
  }
}

class CtrlMessage {
  // Id сообщения
  final String? id;

  // Id чата (поле `topic` на wire)
  final String? topic;

  // Код сообщения
  final int? code;

  // Текст сообщения
  final String? text;

  // Временная метка сообщения
  final DateTime? ts;

  final dynamic params;

  CtrlMessage({
    this.id,
    this.topic,
    this.code,
    this.text,
    this.ts,
    this.params,
  });

  static CtrlMessage fromMessage(Map<String, dynamic> msg) {
    return CtrlMessage(
      id: msg['id'],
      code: msg['code'],
      text: msg['text'],
      topic: msg['topic'],
      params: msg['params'],
      ts: Tools.parseDateTime(msg['ts']),
    );
  }
}

class MetaMessage {
  // Id сообщения
  final String? id;

  // Id чата (поле `topic` на wire)
  final String? topic;

  // Временная метка сообщения
  final DateTime? ts;

  // Описание чата, необязательно
  final ChatInfo? desc;

  // Подписчики чата или подписки пользователя, необязательно
  final List<Dialog>? sub;

  // Теги чата или пользователя (для `me`)
  final List<String>? tags;

  // Массив учётных данных пользователя
  final List<Credential>? cred;

  // Последняя применимая транзакция удаления
  final DeleteTransaction? del;

  MetaMessage({
    this.id,
    this.topic,
    this.ts,
    this.desc,
    this.sub,
    this.tags,
    this.cred,
    this.del,
  });

  static MetaMessage fromMessage(Map<String, dynamic> msg) {
    List<dynamic>? sub = msg['sub'];

    return MetaMessage(
      id: msg['id'],
      topic: msg['topic'],
      ts: Tools.parseDateTime(msg['ts']),
      desc: msg['desc'] != null ? ChatInfo.fromMessage(msg['desc']) : null,
      sub: sub != null
          ? sub
                .whereType<Map>()
                .map(
                  (item) => Dialog.fromMessage(Map<String, dynamic>.from(item)),
                )
                .toList()
          : [],
      tags: msg['tags']?.cast<String>(),
      cred: msg['cred'] != null && msg['cred'].length > 0
          ? msg['cred']
                .map((dynamic cred) => Credential.fromMessage(cred))
                .toList()
                .cast<Credential>()
          : [],
      del: msg['del'] != null
          ? DeleteTransaction.fromMessage(msg['del'])
          : null,
    );
  }
}

class DataMessage {
  // Чат, распространивший сообщение (поле `topic` на wire)
  final String? topic;

  // id пользователя, опубликовавшего сообщение; может отсутствовать, если сообщение сгенерировано сервером
  final String? from;

  // набор строковых пар ключ-значение, переданных без изменений из {pub}, необязательно
  final Map<String, dynamic>? head;

  // Временная метка
  final DateTime? ts;

  // Последовательный Id, выданный сервером
  int? seq;

  // объект, содержимое приложения в точности как опубликовано пользователем в сообщении {pub}
  final dynamic content;

  bool? noForwarding = false;

  int? hi;

  DataMessage({
    this.topic,
    this.from,
    this.head,
    this.ts,
    this.seq,
    this.content,
    this.noForwarding,
    this.hi,
  });

  static DataMessage fromMessage(Map<String, dynamic> msg) {
    return DataMessage(
      topic: msg['topic']?.toString(),
      from: msg['from']?.toString(),
      head: msg['head'] is Map
          ? Map<String, dynamic>.from(msg['head'] as Map)
          : null,
      ts: Tools.parseDateTime(msg['ts']),
      seq: msg['seq'],
      content: msg['content'],
      noForwarding: msg['noForwarding'] ?? false,
      hi: msg['hi'],
    );
  }
}

class PresMessage {
  // Чат-получатель уведомления (поле `topic` на wire)
  final String? topic;

  // Чат или пользователь, затронутые изменением
  final String? src;

  // что изменилось, всегда присутствует
  final String? what;

  // "what" равен "msg", Id сообщения, выданный сервером, необязательно
  int? seq;

  // "what" равен "del", обновление Id транзакции удаления.
  final int? clear;

  // Массив диапазонов, "what" равен "del", диапазоны Id удалённых сообщений, необязательно
  final List<DeleteTransactionRange>? delseq;

  // Строка User Agent, идентифицирующая клиент
  final String? ua;

  // Пользователь, выполнивший действие, необязательно
  final String? act;

  // Пользователь, затронутый действием, необязательно
  final String? tgt;

  // Изменения режима доступа, "what" равен "acs", необязательно
  final AccessMode? acs;

  final AccessMode? dacs;

  final DateTime? ts;

  // Last seen: при `what == "off"` может содержать время ухода в офлайн
  final DateTime? ls;

  PresMessage({
    this.topic,
    this.src,
    this.what,
    this.seq,
    this.clear,
    this.delseq,
    this.ua,
    this.act,
    this.tgt,
    this.acs,
    this.dacs,
    this.ts,
    this.ls,
  });

  static PresMessage fromMessage(Map<String, dynamic> msg) {
    return PresMessage(
      topic: msg['topic'],
      src: msg['src'],
      what: msg['what'],
      seq: msg['seq'],
      clear: msg['clear'],
      delseq: msg['delseq'] != null && msg['delseq'].length != null
          ? msg['delseq']
                .map((seq) => DeleteTransactionRange.fromMessage(seq))
                .toList()
          : [],
      ua: msg['ua'],
      act: msg['act'],
      tgt: msg['tgt'],
      acs: msg['acs'] != null ? AccessMode(msg['acs']) : null,
      dacs: msg['dacs'] != null ? AccessMode(msg['dacs']) : null,
      ts: Tools.parseDateTime(msg['ts']),
      ls: Tools.parseDateTime(msg['ls']),
    );
  }
}

class InfoMessage {
  // Затронутый чат (поле `topic` на wire)
  final String? topic;

  // id пользователя, опубликовавшего сообщение, всегда присутствует
  final String? from;

  // строка, одно из "kp", "recv", "read", см. клиентский {note}
  final String? what;

  // ID сообщения, которое клиент подтвердил, гарантируется 0 < read <= recv <= {ctrl.params.seq}; присутствует для rcpt и read
  final int? seq;

  // Временная метка события (для read/recv fan-out и kp), необязательно
  final DateTime? ts;

  InfoMessage({this.topic, this.from, this.what, this.seq, this.ts});

  static InfoMessage fromMessage(Map<String, dynamic> msg) {
    return InfoMessage(
      topic: msg['topic'],
      from: msg['from'],
      what: msg['what'],
      seq: msg['seq'],
      ts: Tools.parseDateTime(msg['ts']),
    );
  }
}
