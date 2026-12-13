import 'package:voosu_sdk/src/application/packet_gateway.dart';
import 'package:voosu_sdk/src/core/chat_context.dart';
import 'package:voosu_sdk/src/core/utils/tools.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/chat.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/domain/chat/me.dart';
import 'package:voosu_sdk/src/domain/chat/search.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;

// Подписки, реестр чатов, {sub} / {leave}
class SubscriptionService {
  SubscriptionService(this._gateway, this._packets, this._cache, this._topics);

  final PacketGateway _gateway;
  final PacketGenerator _packets;
  final CacheManager _cache;
  final ChatContext _topics;

  Future subscribe(
    String? topicName,
    GetQuery getParams,
    SetParams? setParams,
  ) {
    final packet = _packets.generate(packet_types.Sub, topicName);
    final data = packet.data as SubPacketData;

    if (topicName == '' || topicName == null) {
      topicName = topic_names.TOPIC_NEW;
    }

    data.get = getParams;

    if (setParams != null) {
      // `set` должен быть создан до присваивания полей - иначе имя группы на create теряется
      data.set ??= SetParams();

      if (setParams.sub != null) {
        data.set!.sub = setParams.sub;
      }

      if (setParams.desc != null) {
        if (Tools.isNewGroupTopicName(topicName)) {
          data.set!.desc = setParams.desc;
        } else if (Tools.isP2PTopicName(topicName) &&
            setParams.desc?.defacs != null) {
          data.set!.desc = ChatInfo(defacs: setParams.desc?.defacs);
        }
      }

      if (setParams.tags != null) {
        data.set!.tags = setParams.tags;
      }
    }

    packet.data = data;
    return _gateway.send(packet);
  }

  Future leave(String topicName, bool unsubscribe) {
    final packet = _packets.generate(packet_types.Leave, topicName);
    final data = packet.data as LeavePacketData;
    data.unsub = unsubscribe;
    packet.data = data;
    return _gateway.send(packet);
  }

  Chat? getChat(String? topicName) {
    Chat? topic = _cache.get('topic', topicName ?? '');
    if (topic == null && topicName != null) {
      // Уже есть Chat под другим ключом с этим name (после P2P remap)
      final aliased = _cache.findTopicByName(topicName);
      if (aliased != null) {
        _cache.put('topic', topicName, aliased);
        return aliased;
      }

      if (topicName == topic_names.TOPIC_ME) {
        topic = Me(_topics);
      } else if (topicName == topic_names.TOPIC_FND) {
        topic = Search(_topics);
      } else {
        topic = Chat(topicName, _topics);
      }

      _cache.put('topic', topicName, topic);
    }

    return topic;
  }

  Chat createGroupChat() => Chat(topic_names.TOPIC_NEW, _topics);

  Chat createChannel() => Chat(topic_names.TOPIC_NEW_CHAN, _topics);

  Chat createPrivateChat(String peerUserId) => Chat(peerUserId, _topics);
}
