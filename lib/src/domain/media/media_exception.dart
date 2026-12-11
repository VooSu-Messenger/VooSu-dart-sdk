// Ошибка media-операции (upload/download)
class MediaException implements Exception {
  final String message;

  // Код ответа сервера (если есть)
  final int? code;

  const MediaException(this.message, {this.code});

  @override
  String toString() => code == null
      ? 'MediaException: $message'
      : 'MediaException($code): $message';
}
