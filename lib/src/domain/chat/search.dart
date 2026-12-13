import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;

// Специальный случай Chat для поиска пользователей (`fnd`)
class Search extends Chat {
  // Список пользователей: uid -> Dialog
  Map<String, Dialog> _contacts = {};

  Search(ChatContext ctx) : super(topic_names.TOPIC_FND, ctx);

  // Переопределение исходного Chat.processMetaSub
  @override
  void processMetaSub(List<Dialog> subscriptions) {
    _contacts = {};

    for (var sub in subscriptions) {
      var indexBy = sub.topic ?? sub.user ?? '';
      _contacts[indexBy] = sub;
      onMetaSub.add(sub);
    }

    onSubsUpdated.add(_contacts.values.toList());
  }

  @override
  void dropLocalState() {
    _contacts = {};
    super.dropLocalState();
  }

  // Публикация в Search не поддерживается
  @override
  Future<CtrlMessage?> sendMessage(
    dynamic content, {
    Map<String, dynamic>? head,
  }) {
    return Future.error(Exception("Публикация в 'fnd' не поддерживается"));
  }

  // Перед поиском сбрасываем прошлые результаты; после ответа сервера `processMetaSub` заполнит список заново (нельзя чистить после ctrl - meta приходит раньше и иначе результаты сразу затираются)
  @override
  Future<CtrlMessage> setMeta(SetParams params) async {
    if (_contacts.isNotEmpty) {
      _contacts = {};
      onSubsUpdated.add([]);
    }
    return super.setMeta(params);
  }

  List<Dialog> get results {
    return _contacts.values.toList();
  }

  /// Поиск пользователей и discoverable-групп по имени / @username.
  /// [limit]/[offset] - пагинация на сервере (`desc.public.limit|offset`).
  Future<CtrlMessage> searchUsers(String query, {int? limit, int? offset}) {
    final public = <String, dynamic>{'fn': query.trim()};
    if (limit != null && limit > 0) {
      public['limit'] = limit;
    }

    if (offset != null && offset >= 0) {
      public['offset'] = offset;
    }

    return setMeta(SetParams(desc: ChatInfo(public: public)));
  }
}
