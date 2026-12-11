import 'dart:convert';
import 'dart:typed_data';

// Бинарные фреймы media-протокола VooSu (VUUP - upload, VUDP - download).
// Все числа - big-endian, версия фрейма = 1.

// Магическая последовательность upload-фрейма (клиент -> сервер)
const List<int> vuupMagic = [0x56, 0x55, 0x55, 0x50]; // "VUUP"

// Магическая последовательность download-фрейма (сервер -> клиент)
const List<int> vudpMagic = [0x56, 0x55, 0x44, 0x50]; // "VUDP"

// Версия бинарных фреймов
const int mediaFrameVersion = 1;

// Декодированный download-фрейм VUDP
class VudpFrame {
  final String fileId;
  final int partIndex;
  final Uint8List payload;

  const VudpFrame({
    required this.fileId,
    required this.partIndex,
    required this.payload,
  });
}

// Декодированный upload-фрейм VUUP (нужен в основном для тестов)
class VuupFrame {
  final String uploadId;
  final int partIndex;
  final int crc32;
  final Uint8List payload;

  const VuupFrame({
    required this.uploadId,
    required this.partIndex,
    required this.crc32,
    required this.payload,
  });
}

// Таблица CRC32 (IEEE 802.3, полином 0xEDB88320) - совпадает с crc32fast
final Uint32List _crcTable = _buildCrcTable();

Uint32List _buildCrcTable() {
  final table = Uint32List(256);
  for (var i = 0; i < 256; i++) {
    var c = i;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (0xEDB88320 ^ (c >>> 1)) : (c >>> 1);
    }

    table[i] = c & 0xFFFFFFFF;
  }

  return table;
}

// CRC32 (IEEE) от [data]. Для инкрементального расчёта передайте предыдущее значение в [crc]
int crc32(List<int> data, [int crc = 0]) {
  var c = (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
  for (var i = 0; i < data.length; i++) {
    c = _crcTable[(c ^ data[i]) & 0xFF] ^ (c >>> 8);
  }

  return (c ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

// Собрать upload-фрейм VUUP:
// "VUUP" + ver + uid_len u8 + upload_id + part_index u32 + crc32 u32 + payload_len u32 + payload
// CRC считается только от payload.
Uint8List encodeVuup(String uploadId, int partIndex, List<int> payload) {
  return _encodeVuupWithCrc(uploadId, partIndex, crc32(payload), payload);
}

Uint8List _encodeVuupWithCrc(
  String uploadId,
  int partIndex,
  int crc,
  List<int> payload,
) {
  final uid = utf8.encode(uploadId);
  if (uid.isEmpty || uid.length > 0xFF) {
    throw ArgumentError('некорректная длина upload_id');
  }

  final out = Uint8List(4 + 1 + 1 + uid.length + 12 + payload.length);
  final view = ByteData.sublistView(out);
  var pos = 0;
  out.setRange(pos, pos += 4, vuupMagic);
  out[pos++] = mediaFrameVersion;
  out[pos++] = uid.length;
  out.setRange(pos, pos += uid.length, uid);
  view.setUint32(pos, partIndex, Endian.big);
  pos += 4;
  view.setUint32(pos, crc, Endian.big);
  pos += 4;
  view.setUint32(pos, payload.length, Endian.big);
  pos += 4;
  out.setRange(pos, pos + payload.length, payload);
  return out;
}

// Разобрать download-фрейм VUDP:
// "VUDP" + ver + fid_len u8 + file_id + part_index u32 + payload_len u32 + payload.
// Бросает [FormatException] при некорректном фрейме.
VudpFrame decodeVudp(Uint8List raw) {
  final r = _FrameReader(raw);
  r.expectMagic(vudpMagic, 'VUDP');
  r.expectVersion();
  final fileId = r.readId('file_id');
  final partIndex = r.readU32();
  final payloadLen = r.readU32();
  final payload = r.take(payloadLen);
  r.expectEnd();
  return VudpFrame(fileId: fileId, partIndex: partIndex, payload: payload);
}

// Разобрать upload-фрейм VUUP (обратная операция к [encodeVuup])
VuupFrame decodeVuup(Uint8List raw) {
  final r = _FrameReader(raw);
  r.expectMagic(vuupMagic, 'VUUP');
  r.expectVersion();
  final uploadId = r.readId('upload_id');
  final partIndex = r.readU32();
  final crc = r.readU32();
  final payloadLen = r.readU32();
  final payload = r.take(payloadLen);
  r.expectEnd();
  return VuupFrame(
    uploadId: uploadId,
    partIndex: partIndex,
    crc32: crc,
    payload: payload,
  );
}

// Собрать download-фрейм VUDP (серверная сторона, нужна для тестов)
Uint8List encodeVudp(String fileId, int partIndex, List<int> payload) {
  final fid = utf8.encode(fileId);
  if (fid.isEmpty || fid.length > 0xFF) {
    throw ArgumentError('некорректная длина file_id');
  }

  final out = Uint8List(4 + 1 + 1 + fid.length + 8 + payload.length);
  final view = ByteData.sublistView(out);
  var pos = 0;
  out.setRange(pos, pos += 4, vudpMagic);
  out[pos++] = mediaFrameVersion;
  out[pos++] = fid.length;
  out.setRange(pos, pos += fid.length, fid);
  view.setUint32(pos, partIndex, Endian.big);
  pos += 4;
  view.setUint32(pos, payload.length, Endian.big);
  pos += 4;
  out.setRange(pos, pos + payload.length, payload);

  return out;
}

// Последовательное чтение полей бинарного фрейма с проверкой границ
class _FrameReader {
  final Uint8List _buf;
  final ByteData _view;
  int _pos = 0;

  _FrameReader(this._buf) : _view = ByteData.sublistView(_buf);

  Uint8List take(int n) {
    if (n < 0 || _pos + n > _buf.length) {
      throw const FormatException('фрейм обрезан');
    }

    final out = Uint8List.sublistView(_buf, _pos, _pos + n);
    _pos += n;
    return out;
  }

  int readU8() => take(1)[0];

  int readU32() {
    if (_pos + 4 > _buf.length) {
      throw const FormatException('фрейм обрезан');
    }

    final v = _view.getUint32(_pos, Endian.big);
    _pos += 4;
    return v;
  }

  void expectMagic(List<int> magic, String name) {
    final got = take(4);
    for (var i = 0; i < 4; i++) {
      if (got[i] != magic[i]) {
        throw FormatException('неверный magic фрейма (ожидался $name)');
      }
    }
  }

  void expectVersion() {
    if (readU8() != mediaFrameVersion) {
      throw const FormatException('неподдерживаемая версия фрейма');
    }
  }

  String readId(String what) {
    final len = readU8();
    if (len == 0) {
      throw FormatException('пустой $what в фрейме');
    }

    return utf8.decode(take(len));
  }

  void expectEnd() {
    if (_pos != _buf.length) {
      throw const FormatException('лишние байты после payload');
    }
  }
}
