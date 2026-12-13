library;

String? photoFromPublic(dynamic public) {
  if (public is! Map) {
    return null;
  }
  final value = public['photo'];
  if (value == null) {
    return null;
  }
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}
