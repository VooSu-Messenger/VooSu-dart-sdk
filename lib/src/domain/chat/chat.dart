import 'package:meta/meta.dart';
import 'package:rxdart/rxdart.dart';

import 'dart:math';

import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/domain/chat/message_status.dart'
    as message_status;
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;
import 'package:voosu_sdk/src/domain/chat/delete_transaction.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/dialog_prefs.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/domain/access/access_mode.dart';
import 'package:voosu_sdk/src/domain/chat/credential.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/domain/builders/meta_get_builder.dart';
import 'package:voosu_sdk/src/domain/chat/del_range.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/core/logger/logger_service.dart';
import 'package:voosu_sdk/src/application/protocol_service.dart';
import 'package:voosu_sdk/src/domain/access/def_acs.dart';
import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/core/utils/values.dart';
import 'package:voosu_sdk/src/core/utils/protocol_response.dart';
import 'package:voosu_sdk/src/application/auth/auth_service.dart';
import 'package:voosu_sdk/src/core/utils/sorted_cache.dart';
import 'package:voosu_sdk/src/domain/chat/me.dart';
import 'package:voosu_sdk/src/domain/chat/message_gaps.dart';

part 'chat_subscribe.dart';
part 'chat_messaging.dart';
part 'chat_messages.dart';
part 'chat_routing.dart';
part 'chat_meta.dart';

enum ChatType { p2p, group, channel, unknown }

abstract class ChatBase {
  String? name;

  // Публичный id чата (wire topic name: `usr...`, `grp...`, `me`, `fnd`)
  String? get chatId => name;
  DateTime? created;
  late DateTime updated;
  DateTime? touched;
  AccessMode acs = AccessMode(null);
  dynamic private;
  dynamic public;

  final Map<String, Dialog> _users = {};
  int _maxSeq = 0;
  int _minSeq = 0;
  bool _noEarlierMsgs = false;
  int _maxDel = 0;
  late List<String> tags;
  final SortedCache<DataMessage> _messages = SortedCache<DataMessage>(
    (a, b) => (a.seq ?? 0) - (b.seq ?? 0),
    true,
  );

  bool isOpen = false;
  late DateTime _lastDescUpdate;
  DateTime? _lastSubsUpdate;
  bool _new = true;

  int? clear;
  DefAcs? defacs;
  int? read;
  int? recv;
  String? status;
  int? seq;

  final ChatContext _ctx;
  late AuthService _authService;
  late CacheManager _cacheManager;
  late ClientService _protocol;
  late ConfigService _configService;
  late LoggerService _loggerService;

  PublishSubject<DataMessage?> onNewMessage = PublishSubject<DataMessage?>();
  PublishSubject<MetaMessage> onMeta = PublishSubject<MetaMessage>();
  PublishSubject<ChatBase> onMetaDesc = PublishSubject<ChatBase>();
  PublishSubject<Dialog> onMetaSub = PublishSubject<Dialog>();
  PublishSubject<PresMessage> onUserStatus = PublishSubject<PresMessage>();
  PublishSubject<InfoMessage> onChatAction = PublishSubject<InfoMessage>();
  PublishSubject<List<Dialog>> onSubsUpdated = PublishSubject<List<Dialog>>();
  PublishSubject<List<String>> onTagsUpdated = PublishSubject<List<String>>();
  PublishSubject<int> onAllMessagesReceived = PublishSubject<int>();

  ChatBase(String topicName, ChatContext ctx) : _ctx = ctx {
    _bindDependencies();
    name = topicName;
    updated = DateTime.now();
    _lastDescUpdate = updated;
    tags = [];
  }

  void _bindDependencies() {
    _authService = _ctx.auth;
    _cacheManager = _ctx.cache;
    _loggerService = _ctx.logger;
    _protocol = _ctx.voosu;
    _configService = _ctx.config;
  }

  @protected
  ClientService get voosuService => _protocol;

  @protected
  CacheManager get cacheManager => _cacheManager;

  @protected
  LoggerService get loggerService => _loggerService;

  String? getType() {
    return Tools.topicType(name ?? '');
  }

  AccessMode getAccessMode() {
    return acs;
  }

  DefAcs? getDefaultAccess() {
    return defacs;
  }

  MetaGetBuilder startMetaQuery() {
    return MetaGetBuilder(this as Chat, _ctx);
  }

  bool isArchived() {
    return DialogPrefs.fromPrivate(private).archived;
  }

  bool isChannel() {
    return Tools.isChannelTopicName(name ?? '');
  }

  bool isGroup() {
    return Tools.isGroupTopicName(name ?? '');
  }

  bool isP2P() {
    return Tools.isP2PTopicName(name ?? '');
  }

  ChatType get type {
    if (isP2P()) return ChatType.p2p;

    if (isGroup()) return ChatType.group;

    if (isChannel()) return ChatType.channel;

    return ChatType.unknown;
  }

  DateTime get lastDescUpdate {
    return _lastDescUpdate;
  }

  DateTime? get lastSubsUpdate {
    return _lastSubsUpdate;
  }

  int get maxSeq {
    return _maxSeq;
  }

  int get minSeq {
    return _minSeq;
  }

  bool get noEarlierMsgs {
    return _noEarlierMsgs;
  }

  int get maxDel {
    return _maxDel;
  }

  Future getMeta(GetQuery params);
  Future loadHistory(int limit, bool forward);
  Future syncFrom({int? sinceSeq, int limit = 50});
  Future fillGaps({int limit = 100});
  void processMetaDesc(ChatInfo desc);
  void processMetaSub(List<Dialog> subscriptions);
  void processMetaTags(List<String> tags);
  void processMetaCreds(List<Credential> cred, bool update);
  void processDelMessages(int clear, List<DeleteTransactionRange> delseq);
  void routeData(DataMessage data);
  void resetSubscription();
  void dropLocalState();
  void _gone();
  void flushMessageRange(int fromId, int untilId);
  DataMessage? flushMessage(int seqId);
  void _updateDeletedRanges();
  Dialog? subscriber(String userId);
}

class Chat extends ChatBase
    with
        ChatSubscribeMixin,
        MessagingMixin,
        MessagesMixin,
        ChatRoutingMixin,
        MetaMixin {
  Chat(super.topicName, super.ctx);
}
