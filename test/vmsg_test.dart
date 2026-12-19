import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voosu_sdk/src/protocol/binary/vmsg.dart';
import 'package:voosu_sdk/src/domain/e2e/e2e_box.dart';

void main() {
  test('roundtrip hi', () {
    final raw = encodeVmsg('hi', {'id': '1', 'ver': 1, 'build': 4, 'ua': 'x'});
    expect(isVmsg(raw), isTrue);
    final d = decodeVmsg(raw);
    expect(d.kind, kindHi);
    expect(d.body['build'], 4);
    expect(d.body['ver'], 1);
  });

  test('truncated', () {
    final raw = encodePing();
    expect(
      () => decodeVmsg(raw.sublist(0, raw.length - 1)),
      throwsFormatException,
    );
  });

  test('wrong magic', () {
    final raw = encodeVmsg('note', {'topic': 'me', 'what': 'kp'});
    raw[0] = 0x58;
    expect(() => decodeVmsg(raw), throwsFormatException);
  });

  test('not vuup/vudp', () {
    expect(isVmsg(Uint8List.fromList('VUUP....'.codeUnits)), isFalse);
    expect(isVmsg(Uint8List.fromList('VUDP....'.codeUnits)), isFalse);
  });

  test('e2e seal/open', () {
    final box = E2eBox();
    final key = List<int>.generate(32, (i) => i);
    box.setTopicKey('grp1', key);
    final sealed = box.seal('grp1', {'text': 'secret'});
    expect(sealed['e2e'], isTrue);
    expect(box.open('grp1', sealed)['text'], 'secret');
    expect(box.open('other', sealed)['e2e'], isTrue);
  });
}
