import 'package:voosu_sdk/src/domain/chat/chat_info.dart';
import 'package:voosu_sdk/src/domain/chat/dialog.dart';
import 'package:voosu_sdk/src/domain/chat/credential.dart';

class SetParams {
  ChatInfo? desc;
  Dialog? sub;
  List<String>? tags;
  Credential? cred;

  SetParams({this.desc, this.sub, this.tags, this.cred});

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'desc': desc?.toJson(),
      'sub': sub?.toJson(),
      'tags': tags,
      'cred': cred?.toJson(),
    };
    map.removeWhere((_, value) => value == null);
    return map;
  }
}
