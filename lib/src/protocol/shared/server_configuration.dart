class ServerConfiguration {
  final String? build;
  final int? maxFileUploadSize;
  final int? maxMessageSize;
  final int? maxSubscriberCount;
  final int? maxTagCount;
  final int? maxTagLength;
  final int? minTagLength;
  final String? ver;

  // Максимальный размер одной части media-файла (байты)
  final int? maxPartSize;

  // Сколько частей одного файла можно слать параллельно
  final int? maxParallelParts;

  // Время жизни незавершённой загрузки (staging) в секундах
  final int? stagingTtlSeconds;

  ServerConfiguration({
    this.build,
    this.maxFileUploadSize,
    this.maxMessageSize,
    this.maxSubscriberCount,
    this.maxTagCount,
    this.maxTagLength,
    this.minTagLength,
    this.ver,
    this.maxPartSize,
    this.maxParallelParts,
    this.stagingTtlSeconds,
  });
}
