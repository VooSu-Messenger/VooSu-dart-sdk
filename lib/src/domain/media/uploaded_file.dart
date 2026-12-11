// Результат успешной загрузки файла ({up done})
class UploadedFile {
  // Id файла на сервере (используется как `ref` в typed content)
  final String fileId;

  // MIME-тип
  final String mime;

  // Имя файла
  final String name;

  // Размер в байтах
  final int size;

  const UploadedFile({
    required this.fileId,
    required this.mime,
    required this.name,
    required this.size,
  });

  factory UploadedFile.fromWire(Map<dynamic, dynamic> map) {
    return UploadedFile(
      fileId: (map['fileId'] ?? '').toString(),
      mime: (map['mime'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      size: (map['size'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {'fileId': fileId, 'mime': mime, 'name': name, 'size': size};
  }

  @override
  String toString() => 'UploadedFile($fileId, $mime, $name, $size)';
}
