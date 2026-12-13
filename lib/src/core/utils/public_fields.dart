library;

import 'package:voosu_sdk/src/core/utils/values.dart';

String? photoFromPublic(dynamic public) {
  if (public is! Map) {
    return null;
  }
  final value = public['photo'];
  if (value == null) {
    return null;
  }
  final text = value.toString().trim();
  if (text.isEmpty || text == DEL_CHAR) {
    return null;
  }
  return text;
}

/// Merge `public` maps: null / DEL_CHAR в incoming удаляет ключ
dynamic mergePublicFields(dynamic current, dynamic incoming) {
  if (incoming == null) {
    return current;
  }

  if (current is Map && incoming is Map) {
    final out = <String, dynamic>{
      ...Map<String, dynamic>.from(current),
      ...Map<String, dynamic>.from(incoming),
    };
    out.removeWhere((_, v) => v == null || v == DEL_CHAR);
    return out;
  }

  if (incoming is Map) {
    final out = Map<String, dynamic>.from(incoming);
    out.removeWhere((_, v) => v == null || v == DEL_CHAR);
    return out;
  }

  return incoming;
}
