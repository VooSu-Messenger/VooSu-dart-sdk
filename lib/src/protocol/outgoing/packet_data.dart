import 'package:voosu_sdk/src/domain/builders/get_query.dart';
import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/credential.dart';
import 'package:voosu_sdk/src/domain/chat/del_range.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/set_params.dart';

abstract class PacketData {
  Map<String, dynamic> toMap();
}

dynamic _wireValue(dynamic value) {
  if (value == null) {
    return null;
  }

  if (value is SetParams) {
    return value.toMap();
  }

  if (value is GetQuery) {
    return value.toMap();
  }

  if (value is ChatInfo) {
    return value.toJson();
  }

  if (value is Dialog) {
    return value.toJson();
  }

  if (value is Credential) {
    return value.toJson();
  }

  if (value is DelRange) {
    return value.toJson();
  }

  if (value is DateTime) {
    return value.toIso8601String();
  }

  if (value is List) {
    return value.map(_wireValue).toList();
  }

  if (value is Map) {
    return value.map((key, item) => MapEntry(key, _wireValue(item)));
  }

  return value;
}

class HiPacketData extends PacketData {
  final int ver;
  final int build;
  final String? ua;
  final String? dev;
  final String? lang;
  final String? platf;

  HiPacketData({
    this.ua,
    required this.ver,
    required this.build,
    this.dev,
    this.lang,
    this.platf,
  });

  @override
  Map<String, dynamic> toMap() {
    return {
      'ua': ua ?? '',
      'ver': ver,
      'build': build,
      'dev': dev ?? '',
      'lang': lang ?? '',
      'platf': platf ?? '',
    };
  }
}

class LoginPacketData extends PacketData {
  String? scheme;
  String? secret;
  List<Map<String, dynamic>>? cred;

  LoginPacketData({this.scheme, this.secret, this.cred});

  @override
  Map<String, dynamic> toMap() {
    return {'scheme': scheme, 'secret': secret, 'cred': cred};
  }
}

class SubPacketData extends PacketData {
  String? topic;
  SetParams? set;
  GetQuery? get;

  SubPacketData({this.topic, this.set, this.get});

  @override
  Map<String, dynamic> toMap() {
    return {'topic': topic, 'set': _wireValue(set), 'get': get?.toMap()};
  }
}

class LeavePacketData extends PacketData {
  final String? topic;
  bool? unsub;

  LeavePacketData({this.topic, this.unsub});

  @override
  Map<String, dynamic> toMap() {
    return {'topic': topic, 'unsub': unsub};
  }
}

class PubPacketData extends PacketData {
  String? topic;
  dynamic head;
  dynamic content;
  int? seq;
  String? from;
  DateTime? ts;

  PubPacketData({
    this.topic,
    this.head,
    this.content,
    this.seq,
    this.from,
    this.ts,
  });

  @override
  Map<String, dynamic> toMap() {
    return {
      'topic': topic,
      'head': _wireValue(head),
      'content': _wireValue(content),
      'seq': seq,
      'from': from,
      'ts': _wireValue(ts),
    };
  }
}

class GetPacketData extends PacketData {
  String? topic;
  String? what;
  dynamic desc;
  dynamic sub;
  dynamic data;
  dynamic find;

  GetPacketData({
    this.topic,
    this.what,
    this.desc,
    this.sub,
    this.data,
    this.find,
  });

  @override
  Map<String, dynamic> toMap() {
    return {
      'topic': topic,
      'what': what,
      'desc': _wireValue(desc),
      'sub': _wireValue(sub),
      'data': _wireValue(data),
      'find': _wireValue(find),
    };
  }
}

class SetPacketData extends PacketData {
  String? topic;
  dynamic desc;
  dynamic sub;
  dynamic cred;
  List<String>? tags;

  SetPacketData({this.topic, this.desc, this.sub, this.tags, this.cred});

  @override
  Map<String, dynamic> toMap() {
    return {
      'topic': topic,
      'desc': _wireValue(desc),
      'sub': _wireValue(sub),
      'tags': tags,
      'cred': _wireValue(cred),
    };
  }
}

class DelPacketData extends PacketData {
  String? topic;
  String? what;
  dynamic delseq;
  dynamic user;
  bool? hard;
  dynamic cred;

  DelPacketData({
    this.topic,
    this.what,
    this.delseq,
    this.user,
    this.hard,
    this.cred,
  });

  @override
  Map<String, dynamic> toMap() {
    return {
      'topic': topic,
      'what': what,
      'delseq': _wireValue(delseq),
      'user': user,
      'hard': hard,
      'cred': _wireValue(cred),
    };
  }
}

class NotePacketData extends PacketData {
  String? topic;
  String? what;
  dynamic seq;

  NotePacketData({this.topic, this.what, this.seq});

  @override
  Map<String, dynamic> toMap() {
    return {'topic': topic, 'what': what, 'seq': seq};
  }
}
