import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';

// Менеджер кэша отвечает за чтение и запись данных в кэш
class CacheManager {
  // Эта карта хранит кэшированные данные
  final Map<String, dynamic> _cache = {};

  // Поместить новые данные в кэш; если данные уже есть, заменить их
  void put(String type, String name, dynamic obj) {
    _cache['$type:$name'] = obj;
  }

  // Получить конкретные данные из кэша по типу и имени
  dynamic get(String type, String name) {
    return _cache['$type:$name'];
  }

  // Удалить конкретную пару ключ-значение из карты кэша
  void delete(String type, String name) {
    _cache.remove('$type:$name');
  }

  // Сброс подписок всех чатов в кэше.
  void forEachChat(void Function(Chat topic) action) {
    for (final entry in _cache.entries) {
      if (entry.key.startsWith('topic:') && entry.value is Chat) {
        action(entry.value as Chat);
      }
    }
  }

  /// Найти Chat по каноническому name
  Chat? findTopicByName(String topicName) {
    Chat? found;
    forEachChat((topic) {
      if (found != null) return;
      if (topic.name == topicName) {
        found = topic;
      }
    });
    return found;
  }

  // Обёртка над функцией `get`, которая получает пользователя из кэша по userId
  Dialog? getUser(String userId) {
    return get('user', userId);
  }

  // Обёртка над функцией `put`, которая помещает пользователя в кэш по userId
  void putUser(String userId, Dialog user) {
    return put('user', userId, user.copy());
  }

  // Обёртка над функцией `delete`, которая удаляет пользователя из кэша по userId
  void deleteUser(String userId) {
    return delete('user', userId);
  }

  // Полный сброс кэша (logout / смена пользователя)
  void clear() {
    _cache.clear();
  }
}
