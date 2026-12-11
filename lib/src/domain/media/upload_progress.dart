// Прогресс загрузки/скачивания файла. Не связан со статусом {ctrl} сообщения в чате
class UploadProgress {
  // Сколько байт уже подтверждено (отправлено и принято сервером / получено)
  final int bytesSent;

  // Полный размер файла в байтах
  final int bytesTotal;

  // Сколько частей уже готово
  final int partsDone;

  // Всего частей
  final int partCount;

  const UploadProgress({
    required this.bytesSent,
    required this.bytesTotal,
    required this.partsDone,
    required this.partCount,
  });

  // Доля выполнения 0.0 .. 1.0
  double get fraction => bytesTotal <= 0 ? 0 : bytesSent / bytesTotal;

  @override
  String toString() =>
      'UploadProgress($bytesSent/$bytesTotal, parts $partsDone/$partCount)';
}
