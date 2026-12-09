import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/me.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';

class MetaGetBuilder {
  late Chat chat;
  Dialog? contact;
  Map<String, dynamic> what = {};

  final ChatContext _ctx;

  MetaGetBuilder(Chat parent, this._ctx) {
    chat = parent;
    var me = _ctx.voosu.getChat(topic_names.TOPIC_ME) as Me?;

    if (me != null && parent.name != null) {
      contact = me.getDialog(parent.name!);
    }
  }

  DateTime _getIms() {
    final cupd = contact?.updated;
    final tupd = chat.lastDescUpdate;
    if (cupd == null) {
      return tupd;
    }

    return tupd.isAfter(cupd) ? cupd : tupd;
  }

  MetaGetBuilder withData(int? since, int? before, int? limit) {
    what['data'] = {'since': since, 'before': before, 'limit': limit};
    return this;
  }

  MetaGetBuilder withLaterData(int? limit) {
    if (chat.maxSeq <= 0) {
      return this;
    }

    return withData((chat.maxSeq > 0 ? chat.maxSeq + 1 : null)!, null, limit);
  }

  MetaGetBuilder withEarlierData(int limit) {
    return withData(null, chat.minSeq > 0 ? chat.minSeq : null, limit);
  }

  MetaGetBuilder withDesc(DateTime? ims) {
    what['desc'] = {'ims': ims};
    return this;
  }

  MetaGetBuilder withLaterDesc() {
    return withDesc(_getIms());
  }

  MetaGetBuilder withSub(DateTime? ims, int? limit, String? userOrTopic) {
    var opts = {'ims': ims, 'limit': limit};
    if (chat.getType() == 'me') {
      opts['topic'] = userOrTopic;
    } else {
      opts['user'] = userOrTopic;
    }

    what['sub'] = opts;

    return this;
  }

  MetaGetBuilder withOneSub(DateTime? ims, String? userOrTopic) {
    return withSub(ims, null, userOrTopic);
  }

  MetaGetBuilder withLaterOneSub(String? userOrTopic) {
    return withOneSub(chat.lastSubsUpdate, userOrTopic);
  }

  MetaGetBuilder withLaterSub(int? limit) {
    var ims = chat.isP2P() ? _getIms() : chat.lastSubsUpdate;
    return withSub(ims, limit, null);
  }

  MetaGetBuilder withTags() {
    what['tags'] = true;
    return this;
  }

  MetaGetBuilder withCred() {
    if (chat.getType() == 'me') {
      what['cred'] = true;
    } else {
      _ctx.logger.error(
        'Некорректный тип чата для MetaGetBuilder:withCreds ${chat.getType()}',
      );
    }

    return this;
  }

  MetaGetBuilder withDel(int? since, int? limit) {
    if (since != null || limit != null) {
      what['del'] = {'since': since, 'limit': limit};
    }

    return this;
  }

  MetaGetBuilder withLaterDel(int limit) {
    if (chat.maxSeq <= 0) {
      return this;
    }

    return withDel(chat.maxDel + 1, limit);
  }

  /// Полнотекстовый поиск по истории сообщений (`{get what=find}`)
  MetaGetBuilder withFind({required String query, String? topic, int? limit}) {
    what['find'] = {
      'query': query,
      if (topic != null && topic.isNotEmpty) 'topic': topic,
      if (limit != null) 'limit': limit,
    };
    return this;
  }

  GetQuery build() {
    var whatKeys = [];
    Map<String, dynamic>? params = <String, dynamic>{};
    for (var key in ['data', 'sub', 'desc', 'tags', 'cred', 'del', 'find']) {
      if (what.containsKey(key)) {
        whatKeys.add(key);
        params[key] = what[key];
      }
    }

    if (whatKeys.isNotEmpty) {
      params['what'] = whatKeys.join(' ');
    } else {
      params = null;
    }

    return GetQuery.fromMessage(params ?? {});
  }
}
