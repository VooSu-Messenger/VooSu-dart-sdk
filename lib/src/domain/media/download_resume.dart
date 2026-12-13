import 'dart:typed_data';

// Уже скачанное начало файла для продолжения после обрыва.
// [bytes] - ровно первые [nextPart] частей по [partSize] байт (bytes.length == nextPart * partSize).
class DownloadResume {
  final Uint8List bytes;

  // Размер части, с которым шло предыдущее скачивание (из DownloadCheckpoint.partSize)
  final int partSize;

  // Индекс первой ещё не полученной части
  final int nextPart;

  const DownloadResume({
    required this.bytes,
    required this.partSize,
    required this.nextPart,
  });

  bool get isValid =>
      partSize > 0 && nextPart > 0 && bytes.length == nextPart * partSize;
}

// Точка сохранения: вызывается после каждой полученной части.
// Приложение может дописывать [payload] в .part-файл и хранить [partIndex] + 1 как nextPart
class DownloadCheckpoint {
  final int partIndex;
  final int partSize;
  final int partCount;

  // Полный размер файла
  final int size;
  final Uint8List payload;

  const DownloadCheckpoint({
    required this.partIndex,
    required this.partSize,
    required this.partCount,
    required this.size,
    required this.payload,
  });

  int get nextPart => partIndex + 1;
  bool get isLast => nextPart >= partCount;
}
