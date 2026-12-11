import 'package:voosu_sdk/src/protocol/outgoing/packet_data.dart';

// Пакет {up}: init / status / done / get.
// Binary-части (VUUP) идут отдельным кадром, см. media_frames.dart
class UpPacketData extends PacketData {
  // init | status | done | get
  String? what;

  // init: размер файла в байтах
  int? size;

  // init: MIME-тип
  String? mime;

  // init: имя файла
  String? name;

  // init: желаемый размер части
  int? partSize;

  // init: отпечаток файла для resume
  String? fingerprint;

  // status / done
  String? uploadId;

  // get
  String? fileId;

  // get: индекс части
  int? part;

  // get: смещение (альтернатива part)
  int? offset;

  // get: длина (альтернатива part)
  int? limit;

  UpPacketData({
    this.what,
    this.size,
    this.mime,
    this.name,
    this.partSize,
    this.fingerprint,
    this.uploadId,
    this.fileId,
    this.part,
    this.offset,
    this.limit,
  });

  @override
  Map<String, dynamic> toMap() {
    return {
      'what': what,
      'size': size,
      'mime': mime,
      'name': name,
      'partSize': partSize,
      'fingerprint': fingerprint,
      'uploadId': uploadId,
      'fileId': fileId,
      'part': part,
      'offset': offset,
      'limit': limit,
    };
  }
}
