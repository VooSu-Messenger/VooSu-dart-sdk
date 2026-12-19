import 'dart:convert';
import 'dart:typed_data';

import 'package:voosu_sdk/src/protocol/incoming/server_messages.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet.dart';
import 'package:voosu_sdk/src/protocol/outgoing/packet_types.dart'
    as packet_types;
import 'package:voosu_sdk/src/protocol/shared/server_configuration.dart';

const List<int> vmsgMagic = [0x56, 0x4D, 0x53, 0x47]; // VMSG
const int vmsgFrameVer = protocolVer;

const int kindPing = 0;
const int kindHi = 1;
const int kindLogin = 2;
const int kindSub = 3;
const int kindLeave = 4;
const int kindPub = 5;
const int kindGet = 6;
const int kindSet = 7;
const int kindDel = 8;
const int kindNote = 9;
const int kindUp = 10;
const int kindCtrl = 11;
const int kindMeta = 12;
const int kindData = 13;
const int kindPres = 14;
const int kindInfo = 15;

const int _bNull = 0;
const int _bFalse = 1;
const int _bTrue = 2;
const int _bI64 = 3;
const int _bStr = 4;
const int _bArr = 5;
const int _bMap = 6;

bool isVmsg(List<int> raw) =>
    raw.length >= 4 &&
    raw[0] == vmsgMagic[0] &&
    raw[1] == vmsgMagic[1] &&
    raw[2] == vmsgMagic[2] &&
    raw[3] == vmsgMagic[3];

int kindOf(String name) {
  switch (name) {
    case 'ping':
      return kindPing;
    case packet_types.Hi:
      return kindHi;
    case packet_types.Login:
      return kindLogin;
    case packet_types.Sub:
      return kindSub;
    case packet_types.Leave:
      return kindLeave;
    case packet_types.Pub:
      return kindPub;
    case packet_types.Get:
      return kindGet;
    case packet_types.Set:
      return kindSet;
    case packet_types.Del:
      return kindDel;
    case packet_types.Note:
      return kindNote;
    case packet_types.Up:
      return kindUp;
    case 'ctrl':
      return kindCtrl;
    case 'meta':
      return kindMeta;
    case 'data':
      return kindData;
    case 'pres':
      return kindPres;
    case 'info':
      return kindInfo;
    default:
      throw FormatException('неизвестный пакет $name');
  }
}

class _W {
  final BytesBuilder b = BytesBuilder(copy: false);

  void u8(int v) => b.addByte(v & 0xff);

  void u32(int v) {
    b.addByte((v >> 24) & 0xff);
    b.addByte((v >> 16) & 0xff);
    b.addByte((v >> 8) & 0xff);
    b.addByte(v & 0xff);
  }

  void i32(int v) => u32(v);

  void i64(int v) {
    final n = ByteData(8)..setInt64(0, v, Endian.big);
    b.add(n.buffer.asUint8List());
  }

  void boolean(bool v) => u8(v ? 1 : 0);

  void str(String s) {
    final bytes = utf8.encode(s);
    u32(bytes.length);
    b.add(bytes);
  }

  void bval(dynamic v) {
    if (v == null) {
      u8(_bNull);
      return;
    }

    if (v is bool) {
      u8(v ? _bTrue : _bFalse);
      return;
    }

    if (v is int) {
      u8(_bI64);
      i64(v);
      return;
    }

    if (v is num) {
      u8(_bI64);
      i64(v.toInt());
      return;
    }

    if (v is String) {
      u8(_bStr);
      str(v);
      return;
    }

    if (v is List) {
      u8(_bArr);
      u32(v.length);
      for (final x in v) {
        bval(x);
      }
      return;
    }

    if (v is Map) {
      u8(_bMap);
      u32(v.length);
      v.forEach((k, x) {
        str('$k');
        bval(x);
      });
      return;
    }

    u8(_bStr);
    str('$v');
  }
}

class _R {
  _R(this.buf);
  final Uint8List buf;
  int pos = 0;

  Uint8List take(int n) {
    if (pos + n > buf.length) {
      throw const FormatException('кадр обрезан');
    }

    final out = buf.sublist(pos, pos + n);
    pos += n;
    return out;
  }

  int u8() => take(1)[0];

  int u32() {
    final b = take(4);
    return (b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3];
  }

  int i32() {
    final v = u32();
    return v > 0x7fffffff ? v - 0x100000000 : v;
  }

  int i64() {
    final b = ByteData.sublistView(take(8));
    return b.getInt64(0, Endian.big);
  }

  bool boolean() => u8() != 0;

  String str() {
    final n = u32();
    if (n == 0) {
      return '';
    }

    return utf8.decode(take(n));
  }

  dynamic bval() {
    switch (u8()) {
      case _bNull:
        return null;
      case _bFalse:
        return false;
      case _bTrue:
        return true;
      case _bI64:
        return i64();
      case _bStr:
        return str();
      case _bArr:
        final n = u32();
        return List<dynamic>.generate(n, (_) => bval());
      case _bMap:
        final n = u32();
        final m = <String, dynamic>{};
        for (var i = 0; i < n; i++) {
          m[str()] = bval();
        }
        return m;
      default:
        throw const FormatException('неизвестный bval');
    }
  }
}

String _s(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v == null) {
    return '';
  }

  return '$v';
}

int _i(Map<String, dynamic> m, String k) {
  final v = m[k];
  if (v is int) {
    return v;
  }

  if (v is num) {
    return v.toInt();
  }

  return 0;
}

bool _b(Map<String, dynamic> m, String k) => m[k] == true;

dynamic _v(Map<String, dynamic> m, String k) => m[k];

void _putS(_W w, Map<String, dynamic> m, String k) => w.str(_s(m, k));

void _setS(Map<String, dynamic> m, String k, String v) {
  if (v.isNotEmpty) {
    m[k] = v;
  }
}

void _setI(Map<String, dynamic> m, String k, int v) {
  m[k] = v;
}

void _setB(Map<String, dynamic> m, String k, bool v) {
  if (v) {
    m[k] = true;
  }
}

void _setV(Map<String, dynamic> m, String k, dynamic v) {
  if (v != null) {
    m[k] = v;
  }
}

Uint8List encodeBody(int kind, Map<String, dynamic> m) {
  final w = _W();
  switch (kind) {
    case kindPing:
      break;
    case kindHi:
      _putS(w, m, 'id');
      w.i32(_i(m, 'ver'));
      w.i32(_i(m, 'build'));
      _putS(w, m, 'ua');
      _putS(w, m, 'dev');
      _putS(w, m, 'lang');
      _putS(w, m, 'platf');
    case kindLogin:
      _putS(w, m, 'id');
      _putS(w, m, 'scheme');
      _putS(w, m, 'secret');
      w.bval(_v(m, 'cred'));
    case kindSub:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      w.bval(_v(m, 'get'));
      w.bval(_v(m, 'set'));
    case kindLeave:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      w.boolean(_b(m, 'unsub'));
    case kindPub:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      w.i32(_i(m, 'seq'));
      _putS(w, m, 'from');
      _putS(w, m, 'ts');
      w.bval(_v(m, 'head'));
      w.bval(_v(m, 'content'));
    case kindGet:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      _putS(w, m, 'what');
      w.bval(_v(m, 'desc'));
      w.bval(_v(m, 'sub'));
      w.bval(_v(m, 'data'));
      w.bval(_v(m, 'find'));
    case kindSet:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      w.bval(_v(m, 'desc'));
      w.bval(_v(m, 'sub'));
      w.bval(_v(m, 'tags'));
      w.bval(_v(m, 'cred'));
    case kindDel:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      _putS(w, m, 'what');
      _putS(w, m, 'user');
      w.boolean(_b(m, 'hard'));
      w.bval(_v(m, 'delseq'));
      w.bval(_v(m, 'cred'));
    case kindNote:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      _putS(w, m, 'what');
      w.bval(_v(m, 'seq'));
    case kindUp:
      _putS(w, m, 'id');
      _putS(w, m, 'what');
      w.i64(_i(m, 'size'));
      _putS(w, m, 'mime');
      _putS(w, m, 'name');
      w.i32(_i(m, 'partSize'));
      _putS(w, m, 'fingerprint');
      _putS(w, m, 'uploadId');
      _putS(w, m, 'fileId');
      w.i32(_i(m, 'part'));
      w.i32(_i(m, 'offset'));
      w.i32(_i(m, 'limit'));
    case kindCtrl:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      w.i32(_i(m, 'code'));
      _putS(w, m, 'ts');
      w.bval(_v(m, 'params'));
    case kindMeta:
      _putS(w, m, 'id');
      _putS(w, m, 'topic');
      _putS(w, m, 'ts');
      w.bval(_v(m, 'desc'));
      w.bval(_v(m, 'sub'));
      w.bval(_v(m, 'tags'));
      w.bval(_v(m, 'cred'));
      w.bval(_v(m, 'del'));
    case kindData:
      _putS(w, m, 'topic');
      _putS(w, m, 'from');
      _putS(w, m, 'ts');
      w.i32(_i(m, 'seq'));
      w.i32(_i(m, 'hi'));
      w.boolean(_b(m, 'noForwarding'));
      w.bval(_v(m, 'head'));
      w.bval(_v(m, 'content'));
    case kindPres:
      _putS(w, m, 'topic');
      _putS(w, m, 'src');
      _putS(w, m, 'what');
      w.i32(_i(m, 'seq'));
      w.i32(_i(m, 'clear'));
      _putS(w, m, 'ua');
      _putS(w, m, 'act');
      _putS(w, m, 'tgt');
      _putS(w, m, 'ts');
      _putS(w, m, 'ls');
      w.bval(_v(m, 'acs'));
      w.bval(_v(m, 'dacs'));
      w.bval(_v(m, 'delseq'));
    case kindInfo:
      _putS(w, m, 'topic');
      _putS(w, m, 'from');
      _putS(w, m, 'what');
      w.i32(_i(m, 'seq'));
      _putS(w, m, 'ts');
    default:
      throw FormatException('неизвестный kind $kind');
  }

  return w.b.toBytes();
}

Map<String, dynamic> _decodeBody(int kind, _R r) {
  final m = <String, dynamic>{};
  switch (kind) {
    case kindPing:
      break;
    case kindHi:
      _setS(m, 'id', r.str());
      _setI(m, 'ver', r.i32());
      _setI(m, 'build', r.i32());
      _setS(m, 'ua', r.str());
      _setS(m, 'dev', r.str());
      _setS(m, 'lang', r.str());
      _setS(m, 'platf', r.str());
    case kindLogin:
      _setS(m, 'id', r.str());
      _setS(m, 'scheme', r.str());
      _setS(m, 'secret', r.str());
      _setV(m, 'cred', r.bval());
    case kindSub:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setV(m, 'get', r.bval());
      _setV(m, 'set', r.bval());
    case kindLeave:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setB(m, 'unsub', r.boolean());
    case kindPub:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setI(m, 'seq', r.i32());
      _setS(m, 'from', r.str());
      _setS(m, 'ts', r.str());
      _setV(m, 'head', r.bval());
      _setV(m, 'content', r.bval());
    case kindGet:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setS(m, 'what', r.str());
      _setV(m, 'desc', r.bval());
      _setV(m, 'sub', r.bval());
      _setV(m, 'data', r.bval());
      _setV(m, 'find', r.bval());
    case kindSet:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setV(m, 'desc', r.bval());
      _setV(m, 'sub', r.bval());
      _setV(m, 'tags', r.bval());
      _setV(m, 'cred', r.bval());
    case kindDel:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setS(m, 'what', r.str());
      _setS(m, 'user', r.str());
      _setB(m, 'hard', r.boolean());
      _setV(m, 'delseq', r.bval());
      _setV(m, 'cred', r.bval());
    case kindNote:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setS(m, 'what', r.str());
      _setV(m, 'seq', r.bval());
    case kindUp:
      _setS(m, 'id', r.str());
      _setS(m, 'what', r.str());
      _setI(m, 'size', r.i64());
      _setS(m, 'mime', r.str());
      _setS(m, 'name', r.str());
      _setI(m, 'partSize', r.i32());
      _setS(m, 'fingerprint', r.str());
      _setS(m, 'uploadId', r.str());
      _setS(m, 'fileId', r.str());
      _setI(m, 'part', r.i32());
      _setI(m, 'offset', r.i32());
      _setI(m, 'limit', r.i32());
    case kindCtrl:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      m['code'] = r.i32();
      _setS(m, 'ts', r.str());
      _setV(m, 'params', r.bval());
    case kindMeta:
      _setS(m, 'id', r.str());
      _setS(m, 'topic', r.str());
      _setS(m, 'ts', r.str());
      _setV(m, 'desc', r.bval());
      _setV(m, 'sub', r.bval());
      _setV(m, 'tags', r.bval());
      _setV(m, 'cred', r.bval());
      _setV(m, 'del', r.bval());
    case kindData:
      _setS(m, 'topic', r.str());
      _setS(m, 'from', r.str());
      _setS(m, 'ts', r.str());
      _setI(m, 'seq', r.i32());
      _setI(m, 'hi', r.i32());
      _setB(m, 'noForwarding', r.boolean());
      _setV(m, 'head', r.bval());
      _setV(m, 'content', r.bval());
    case kindPres:
      _setS(m, 'topic', r.str());
      _setS(m, 'src', r.str());
      _setS(m, 'what', r.str());
      _setI(m, 'seq', r.i32());
      _setI(m, 'clear', r.i32());
      _setS(m, 'ua', r.str());
      _setS(m, 'act', r.str());
      _setS(m, 'tgt', r.str());
      _setS(m, 'ts', r.str());
      _setS(m, 'ls', r.str());
      _setV(m, 'acs', r.bval());
      _setV(m, 'dacs', r.bval());
      _setV(m, 'delseq', r.bval());
    case kindInfo:
      _setS(m, 'topic', r.str());
      _setS(m, 'from', r.str());
      _setS(m, 'what', r.str());
      _setI(m, 'seq', r.i32());
      _setS(m, 'ts', r.str());
    default:
      throw FormatException('неизвестный kind $kind');
  }

  return m;
}

Uint8List encodeVmsg(String name, Map<String, dynamic> body) {
  final kind = kindOf(name);
  final inner = encodeBody(kind, body);
  final w = _W();
  w.b.add(vmsgMagic);
  w.u8(vmsgFrameVer);
  w.u8(kind);
  w.u32(inner.length);
  w.b.add(inner);
  return w.b.toBytes();
}

({int kind, Map<String, dynamic> body}) decodeVmsg(Uint8List raw) {
  final r = _R(raw);
  final mag = r.take(4);
  if (mag[0] != vmsgMagic[0] ||
      mag[1] != vmsgMagic[1] ||
      mag[2] != vmsgMagic[2] ||
      mag[3] != vmsgMagic[3]) {
    throw const FormatException('неверный magic (ожидался VMSG)');
  }

  final ver = r.u8();
  if (ver != vmsgFrameVer) {
    throw FormatException('неподдерживаемый frame_ver $ver');
  }

  final kind = r.u8();
  final n = r.u32();
  final bodyRaw = r.take(n);
  if (r.pos != raw.length) {
    throw const FormatException('лишние байты после body');
  }

  final br = _R(bodyRaw);
  final map = _decodeBody(kind, br);
  if (br.pos != bodyRaw.length) {
    throw const FormatException('лишние байты в body');
  }

  return (kind: kind, body: map);
}

Uint8List encodePacket(Packet packet) {
  final name = packet.name ?? '';
  final map = Map<String, dynamic>.from(packet.toMap());
  if (packet.id != null && packet.id!.isNotEmpty) {
    map['id'] = packet.id;
  }

  map.removeWhere((k, v) => v == null || (v is Map && v.isEmpty));

  return encodeVmsg(name, map);
}

Uint8List encodePing() => encodeVmsg('ping', {});

ServerMessage? decodeServerMessage(Uint8List raw) {
  final decoded = decodeVmsg(raw);
  if (decoded.kind == kindPing) {
    return null;
  }

  final body = decoded.body;
  switch (decoded.kind) {
    case kindCtrl:
      return ServerMessage(ctrl: CtrlMessage.fromMessage(body));
    case kindMeta:
      return ServerMessage(meta: MetaMessage.fromMessage(body));
    case kindData:
      return ServerMessage(data: DataMessage.fromMessage(body));
    case kindPres:
      return ServerMessage(pres: PresMessage.fromMessage(body));
    case kindInfo:
      return ServerMessage(info: InfoMessage.fromMessage(body));
    default:
      return null;
  }
}
