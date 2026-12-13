const int protocolVer = 1;

class ServerConfiguration {
  final int ver;
  final int? maxFileUploadSize;
  final int? maxMessageSize;
  final int? maxSubscriberCount;
  final int minBuild;
  final int latestBuild;
  final int? maxPartSize;
  final int? maxParallelParts;
  final int? stagingTtlSeconds;

  ServerConfiguration({
    required this.ver,
    this.maxFileUploadSize,
    this.maxMessageSize,
    this.maxSubscriberCount,
    required this.minBuild,
    required this.latestBuild,
    this.maxPartSize,
    this.maxParallelParts,
    this.stagingTtlSeconds,
  });
}
