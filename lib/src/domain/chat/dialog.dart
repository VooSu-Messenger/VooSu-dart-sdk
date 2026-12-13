import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/dialog_prefs.dart';
import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';

// Сведения о том, когда собеседник был в сети в последний раз
class Seen {
  // Временная метка
  DateTime? when;

  // User agent клиентского приложения собеседника
  final String? ua;

  Seen({this.when, this.ua});

  static Seen fromMessages(Map<String, dynamic> msg) {
    return Seen(
      ua: msg['ua'],
      when: msg['when'] != null ? DateTime.parse(msg['when']) : DateTime.now(),
    );
  }
}

// Участник / подписка на чат (элемент списка диалогов на `me`)
class Dialog {
  // Id пользователя этой подписки
  String? user;

  // Временная метка последнего изменения подписки, присутствует только для собственных подписок запрашивающего
  DateTime? updated;

  // Временная метка последнего сообщения в чате (в будущем может также включать другие события, например новых подписчиков)
  DateTime? touched;

  DateTime? deleted;
  DateTime? created;

  // Права доступа пользователя
  AccessMode? acs;

  // Id сообщения, которое пользователь через {note} считает прочитанным
  int? read;

  // Аналогично 'read', но для получения (received), необязательно
  int? recv;

  // Если часть сообщений была удалена - наибольший Id удалённого сообщения, необязательно
  int? clear;

  // Определённый приложением объект 'public' пользователя, отсутствует при запросе P2P-чатов
  dynamic public;

  // Определённый приложением объект 'private' пользователя.
  dynamic private;

  // Текущий онлайн-статус пользователя; для группы или P2P - онлайн в этом чате
  // (подписан и слушает сообщения). В ответе на запрос `me`: онлайн ли чат;
  // P2P считается онлайн, если собеседник онлайн (не обязательно подписан);
  // группа - если есть хотя бы один активный подписчик.
  bool? online;

  // Id чата, который описывает эта подписка; только при запросе чата `me`
  String? topic;

  // Id последнего сообщения {data} от сервера; только при запросе чата `me`
  int? seq;

  // Для P2P: когда собеседник был в сети; только при запросе чата `me`
  Seen? seen;

  bool? noForwarding = false;

  String? mode;

  int? unread;

  /// Последнее сообщение для списка диалогов, из `sub.msg`
  DataMessage? lastMessage;

  Dialog({
    this.user,
    this.updated,
    this.touched,
    this.acs,
    this.read,
    this.recv,
    this.clear,
    this.public,
    this.private,
    this.online,
    this.topic,
    this.seq,
    this.seen,
    this.noForwarding,
    this.deleted,
    this.created,
    this.mode,
    this.unread,
    this.lastMessage,
  });

  /// Личные настройки диалога из private (muted / pinned / arch|archived)
  DialogPrefs get prefs => DialogPrefs.fromPrivate(private);

  bool get isMuted => prefs.muted;

  bool get isPinned => prefs.pinned;

  bool get isArchived => prefs.archived;

  /// Когда пользователь/собеседник был в сети: seen.when, иначе public.ls (P2P-диалог) или public.seen (профиль пользователя)
  DateTime? get lastSeen {
    final fromSeen = seen?.when;
    if (fromSeen != null) {
      return fromSeen;
    }

    final pub = public;
    if (pub is Map) {
      return Tools.parseDateTime(pub['ls']) ?? Tools.parseDateTime(pub['seen']);
    }

    return null;
  }

  String? get lastMessagePreview {
    final content = lastMessage?.content;
    if (content is Map && content['text'] != null) {
      final value = content['text'].toString().trim();
      return value.isEmpty ? null : value;
    }

    if (content != null) {
      final value = content.toString().trim();
      return value.isEmpty ? null : value;
    }

    return null;
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{
      'user': user,
      'updated': updated?.toIso8601String(),
      'touched': touched?.toIso8601String(),
      'deleted': deleted?.toIso8601String(),
      'created': created?.toIso8601String(),
      'acs': acs?.jsonHelper(),
      'read': read,
      'recv': recv,
      'clear': clear,
      'public': public,
      'private': private,
      'online': online,
      'topic': topic,
      'seq': seq,
      'mode': mode,
      'unread': unread,
    };
    map.removeWhere((_, value) => value == null);
    return map;
  }

  static Dialog fromMessage(Map<String, dynamic> msg) {
    DataMessage? top;
    final rawTop = msg['msg'];
    if (rawTop is Map) {
      final map = Map<String, dynamic>.from(rawTop);
      map['topic'] ??= msg['topic'];
      top = DataMessage.fromMessage(map);
    }

    Map<String, dynamic>? asMap(dynamic value) {
      if (value is Map<String, dynamic>) {
        return value;
      }

      if (value is Map) {
        return Map<String, dynamic>.from(value);
      }

      return null;
    }

    DateTime? asTime(dynamic value) {
      if (value is DateTime) {
        return value;
      }

      if (value is String && value.isNotEmpty) {
        return DateTime.tryParse(value);
      }

      return null;
    }

    return Dialog(
      user: msg['user']?.toString(),
      updated: asTime(msg['updated']),
      touched: asTime(msg['touched']),
      deleted: asTime(msg['deleted']),
      created: asTime(msg['created']),
      acs: msg['acs'] != null ? AccessMode(msg['acs']) : null,
      read: msg['read'],
      recv: msg['recv'],
      clear: msg['clear'],
      public: asMap(msg['public']) ?? msg['public'],
      private: asMap(msg['private']) ?? msg['private'],
      online: msg['online'],
      topic: msg['topic']?.toString(),
      seq: msg['seq'],
      seen: msg['seen'] is Map
          ? Seen.fromMessages(Map<String, dynamic>.from(msg['seen'] as Map))
          : null,
      noForwarding: msg['noForwarding'] ?? false,
      mode: msg['mode'],
      lastMessage: top,
    );
  }

  Dialog copy() {
    return Dialog(
      user: user,
      updated: updated,
      touched: touched,
      deleted: deleted,
      created: created,
      acs: acs,
      read: read,
      recv: recv,
      clear: clear,
      public: public,
      private: private,
      online: online,
      topic: topic,
      seq: seq,
      seen: seen,
      noForwarding: noForwarding,
      mode: mode,
      unread: unread,
      lastMessage: lastMessage,
    );
  }

  ChatInfo asDesc() {
    return ChatInfo(
      acs: acs,
      clear: clear,
      created: created,
      noForwarding: noForwarding,
      private: private,
      public: public,
      read: read,
      recv: recv,
      seq: seq,
      touched: touched,
      updated: updated,
    );
  }
}
