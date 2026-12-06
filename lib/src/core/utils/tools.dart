import 'dart:math';

import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/protocol/shared/connection_options.dart';
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;
import 'package:voosu_sdk/src/core/utils/values.dart';

// Инициализировать случайный Id сообщения
var messageId = Random().nextInt(0xFFFF) + 0xFFFF;

// Вспомогательные функции и инструменты для работы с данными
class Tools {
  // Создать базовый URL на основе параметров соединения
  static String makeBaseURL(ConnectionOptions config) {
    final scheme = (config.secure ?? false) ? 'wss://' : 'ws://';
    return '$scheme${config.host}/v0/channels?apikey=${config.apiKey}';
  }

  // Получить следующий Id сообщения
  static String getNextUniqueId() {
    messageId++;
    return messageId.toString();
  }

  // Вспомогательный разбор JSON: чтение сообщений и преобразование данных в нативные объекты
  static dynamic jsonParserHelper(Object? key, dynamic value) {
    if (key == 'ts' && value is String) {
      return parseDateTime(value) ?? value;
    }

    if (key == 'acs' && value is Map) {
      return AccessMode(value);
    }

    return value;
  }

  // ISO-8601 / RFC3339 с сервера (в т.ч. длинный chrono to_rfc3339)
  static DateTime? parseDateTime(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is DateTime) {
      return value;
    }

    if (value is String && value.isNotEmpty) {
      try {
        return DateTime.parse(value);
      } catch (_) {
        return null;
      }
    }

    return null;
  }

  // Тип чата по wire-id (usr..., grp..., me, fnd, ...)
  static String? topicType(String topicName) {
    const types = {
      'me': 'me',
      'fnd': 'fnd',
      'grp': 'grp',
      'new': 'grp',
      'nch': 'grp',
      'chn': 'grp',
      'usr': 'p2p',
      'p2p': 'p2p',
      'sys': 'sys',
    };

    if (topicName.length == 2) {
      return types[topicName.substring(0, 2)];
    }

    if (topicName.length < 3) {
      return null;
    }

    return types[topicName.substring(0, 3)];
  }

  // Групповой чат?
  static bool isGroupTopicName(String topicName) {
    return topicType(topicName) == 'grp';
  }

  // P2P-чат?
  static bool isP2PTopicName(String topicName) {
    return topicType(topicName) == 'p2p';
  }

  // Новый групповой чат (префикс `new`)?
  static bool isNewGroupTopicName(String topicName) {
    if (topicName.length < 3) {
      return false;
    }

    final prefix = topicName.substring(0, 3);
    return prefix == topic_names.TOPIC_NEW ||
        prefix == topic_names.TOPIC_NEW_CHAN;
  }

  // Канал?
  static bool isChannelTopicName(String topicName) {
    if (topicName.length < 3) {
      return false;
    }

    final prefix = topicName.substring(0, 3);
    return prefix == topic_names.TOPIC_CHAN ||
        prefix == topic_names.TOPIC_NEW_CHAN;
  }

  // Создать URL с авторизацией
  static String makeAuthorizedURL(ConnectionOptions config, String token) {
    return '${makeBaseURL(config)}&auth=token&secret=$token';
  }

  // Обрезать пробелы, убрать пустые и дублирующиеся элементы
  // Если результат - пустой массив, добавить один элемент "\u2421" (символ Unicode Del)
  static List<String> normalizeArray(List<String> arr) {
    var out = <String>[];

    for (final raw in arr) {
      final tag = raw.trim().toLowerCase();
      if (tag.length > 1) {
        out.add(tag);
      }
    }

    out.sort();
    out = out.toSet().toList();

    if (out.isEmpty) {
      // Добавить один тег с символом Unicode Del, иначе пустой массив неоднозначен.
      // Тег Del будет удалён сервером.
      out.add(DEL_CHAR);
    }

    return out;
  }
}
