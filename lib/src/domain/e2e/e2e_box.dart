import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Содержимое pub/data.
/// Ключ 32 байта на topic (setTopicKey).
/// Шифр: XOR-keystream SHA-256(key||nonce||block) + HMAC-SHA256.
/// Сервер видит только {e2e:true, n, ct, mac} и не разбирает текст.
class E2eBox {
  final _keys = <String, Uint8List>{};
  final _rng = Random.secure();

  void setTopicKey(String topic, List<int> key) {
    if (key.length != 32) {
      throw ArgumentError('ключ E2E - 32 байта');
    }

    _keys[topic] = Uint8List.fromList(key);
  }

  void clearTopicKey(String topic) => _keys.remove(topic);

  bool hasKey(String? topic) => topic != null && _keys.containsKey(topic);

  dynamic seal(String? topic, dynamic content) {
    if (topic == null || content == null) {
      return content;
    }

    final key = _keys[topic];
    if (key == null) {
      return content;
    }

    final plain = Uint8List.fromList(utf8.encode(jsonEncode(content)));
    final nonce = Uint8List(16);
    for (var i = 0; i < nonce.length; i++) {
      nonce[i] = _rng.nextInt(256);
    }

    final ct = _xor(key, nonce, plain);
    final mac = Hmac(sha256, key).convert([...nonce, ...ct]).bytes;
    return {
      'e2e': true,
      'n': base64Encode(nonce),
      'ct': base64Encode(ct),
      'mac': base64Encode(mac),
    };
  }

  dynamic open(String? topic, dynamic content) {
    if (content is! Map || content['e2e'] != true) {
      return content;
    }

    final key = topic == null ? null : _keys[topic];
    if (key == null) {
      return content;
    }

    final n = content['n'];
    final c = content['ct'];
    final m = content['mac'];
    if (n is! String || c is! String || m is! String) {
      return content;
    }

    try {
      final nonce = base64Decode(n);
      final ct = base64Decode(c);
      final mac = base64Decode(m);
      final expect = Hmac(sha256, key).convert([...nonce, ...ct]).bytes;
      if (mac.length != expect.length) {
        return content;
      }

      var diff = 0;
      for (var i = 0; i < mac.length; i++) {
        diff |= mac[i] ^ expect[i];
      }

      if (diff != 0) {
        return content;
      }

      final plain = _xor(key, nonce, ct);
      return jsonDecode(utf8.decode(plain));
    } catch (_) {
      return content;
    }
  }

  static Uint8List _xor(Uint8List key, Uint8List nonce, Uint8List data) {
    final out = Uint8List(data.length);
    const block = 32;
    var offset = 0;
    var i = 0;
    while (offset < data.length) {
      final h = sha256.convert([...key, ...nonce, i >> 24, i >> 16, i >> 8, i]);
      final ks = h.bytes;
      final n = min(block, data.length - offset);
      for (var j = 0; j < n; j++) {
        out[offset + j] = data[offset + j] ^ ks[j];
      }

      offset += n;
      i++;
    }

    return out;
  }
}
