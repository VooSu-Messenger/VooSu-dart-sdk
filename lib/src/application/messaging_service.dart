import 'package:voosu_sdk/src/application/packet_gateway.dart';
import 'package:voosu_sdk/src/core/config/config_service.dart';
import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/del_range.dart';
import 'package:voosu_sdk/src/domain/chat/message.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';
import 'package:voosu_sdk/src/domain/chat/chat_store.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_generator.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/protocol/shared/topic_names.dart' as topic_names;

// Сообщения и метаданные: {pub}, {get}, {set}, {del}, {note}
class MessagingService {
  MessagingService(this._gateway, this._packets, this._config, this._cache);

  final PacketGateway _gateway;
  final PacketGenerator _packets;
  final ConfigService _config;
  final CacheManager _cache;

  Message draftMessage(
    String topicName,
    dynamic data, {
    Map<String, dynamic>? head,
  }) {
    return Message(topicName, data, _packets, head: head);
  }

  Future sendDraft(Message message) {
    message.resetLocalValues();
    return _gateway.send(message.asPubPacket());
  }

  Future getMeta(String topicName, GetQuery params) {
    final packet = _packets.generate(packet_types.Get, topicName);
    final data = packet.data as GetPacketData;
    data.data = params.data?.toMap();
    data.desc = params.desc?.toMap();
    data.what = params.what;
    data.sub = params.sub?.toMap();
    data.find = params.find?.toMap();
    packet.data = data;
    return _gateway.send(packet);
  }

  Future setMeta(String topicName, SetParams params) {
    final packet = _packets.generate(packet_types.Set, topicName);
    final data = packet.data as SetPacketData;
    final what = <String>[];

    if (params.desc != null) {
      what.add('desc');
      data.desc = params.desc;
    }

    if (params.sub != null) {
      what.add('sub');
      data.sub = params.sub;
    }

    if (params.tags != null) {
      what.add('tags');
      data.tags = params.tags;
    }

    if (params.cred != null) {
      what.add('cred');
      data.cred = params.cred;
    }

    if (what.isEmpty) {
      throw Exception('Некорректные параметры {set}');
    }

    return _gateway.send(packet);
  }

  Future deleteMessages(String topicName, List<DelRange> ranges, bool hard) {
    final packet = _packets.generate(packet_types.Del, topicName);
    final data = packet.data as DelPacketData;
    data.what = 'msg';
    data.delseq = ranges;
    data.hard = hard;
    packet.data = data;
    return _gateway.send(packet);
  }

  Future deleteChat(String topicName, bool hard) async {
    final packet = _packets.generate(packet_types.Del, topicName);
    final data = packet.data as DelPacketData;
    data.what = 'topic';
    data.hard = hard;
    packet.data = data;
    final ctrl = await _gateway.send(packet);
    _cache.delete('topic', topicName);
    return ctrl;
  }

  Future removeChatMember(String topicName, String userId) {
    final packet = _packets.generate(packet_types.Del, topicName);
    final data = packet.data as DelPacketData;
    data.what = 'sub';
    data.user = userId;
    packet.data = data;
    return _gateway.send(packet);
  }

  Future deleteCredential(String method, String value) {
    final packet = _packets.generate(packet_types.Del, topic_names.TOPIC_ME);
    final data = packet.data as DelPacketData;
    data.what = 'cred';
    data.cred = {'meth': method, 'val': value};
    packet.data = data;
    return _gateway.send(packet);
  }

  Future deleteAccount(bool hard) {
    final packet = _packets.generate(packet_types.Del, null);
    final data = packet.data as DelPacketData;
    data.hard = hard;
    data.what = 'user';
    packet.data = data;
    return _gateway.send(packet);
  }

  Future note(String topicName, String what, int seq) {
    if (seq <= 0 || seq >= _config.appSettings.localSeqId) {
      throw Exception('Некорректный id сообщения $seq');
    }

    final packet = _packets.generate(packet_types.Note, topicName);
    // Сервер редко отвечает {ctrl} на note - Future не трекаем
    packet.id = null;
    final data = packet.data as NotePacketData;
    data.what = what;
    data.seq = seq;
    packet.data = data;
    return _gateway.send(packet);
  }

  Future sendChatAction(String topicName) {
    final packet = _packets.generate(packet_types.Note, topicName);
    packet.id = null;
    final data = packet.data as NotePacketData;
    data.what = 'kp';
    packet.data = data;
    return _gateway.send(packet);
  }
}
