import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;

// Специальный случай Chat для поиска контактов и групповых чатов
class Search extends Chat {
  // Список пользователей и чатов: uid или chat id -> Dialog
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
  Future<CtrlMessage?> sendMessage(dynamic content, {bool echo = true}) {
    return Future.error(Exception("Публикация в 'fnd' не поддерживается"));
  }

  // setMeta для Search сбрасывает список контактов в дополнение к отправке сообщения
  @override
  Future<CtrlMessage> setMeta(SetParams params) async {
    var ctrl = await super.setMeta(params);
    if (_contacts.isNotEmpty) {
      _contacts = {};
      onSubsUpdated.add([]);
    }
    
    return ctrl;
  }

  List<Dialog> get results {
    return _contacts.values.toList();
  }

  Future<CtrlMessage> searchPublicChats(String query) {
    return setMeta(SetParams(desc: ChatInfo(public: {'fn': query.trim()})));
  }
}
