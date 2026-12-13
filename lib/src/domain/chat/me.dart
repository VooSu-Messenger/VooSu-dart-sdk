import 'dart:math';

import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/core/utils/protocol_response.dart';
import 'package:voosu_sdk/src/core/utils/public_fields.dart';
import 'package:voosu_sdk/src/core/utils/values.dart';
import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/contact_update.dart';
import 'package:voosu_sdk/src/domain/chat/credential.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;
import 'package:rxdart/rxdart.dart';

part 'me_contacts.dart';
part 'me_credentials.dart';
part 'me_meta.dart';
part 'me_photo.dart';
part 'me_presence.dart';
part 'me_search.dart';

// Базовое состояние чата `me` (диалоги, credentials)
abstract class MeBase extends Chat {
  final Map<String, Dialog> _contacts = {};
  List<Credential> _credentials = [];

  PublishSubject<ContactUpdateEvent> onContactUpdate =
      PublishSubject<ContactUpdateEvent>();
  PublishSubject<List<Credential>> onCredsUpdated =
      PublishSubject<List<Credential>>();

  MeBase(ChatContext ctx) : super(topic_names.TOPIC_ME, ctx);

  @override
  Future<CtrlMessage?> sendMessage(
    dynamic content, {
    Map<String, dynamic>? head,
  }) {
    return Future.error(Exception("Публикация в 'me' не поддерживается"));
  }
}

// Чат `me`: диалоги, credentials, presence, поиск сообщений
class Me extends MeBase
    with
        MeMetaMixin,
        MePhotoMixin,
        MePresenceMixin,
        MeContactsMixin,
        MeCredentialsMixin,
        MeSearchMixin {
  Me(super.ctx);
}
