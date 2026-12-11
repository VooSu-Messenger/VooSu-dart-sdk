import 'dart:convert';
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:voosu_sdk/src/protocol/binary/media_frames.dart';
import 'package:voosu_sdk/voosu_sdk.dart';

void main() {
  group('crc32', () {
    test('совпадает с эталоном IEEE', () {
      expect(crc32(utf8.encode('123456789')), 0xCBF43926);
      expect(crc32(const <int>[]), 0);
      expect(crc32(utf8.encode('hello world')), 0x0D4A1185);
    });

    test('инкрементальный расчёт', () {
      final a = utf8.encode('hello ');
      final b = utf8.encode('world');
      expect(crc32(b, crc32(a)), crc32(utf8.encode('hello world')));
    });
  });

  group('VUUP / VUDP', () {
    test('encodeVuup: раскладка байт', () {
      final payload = utf8.encode('abc');
      final raw = encodeVuup('up1', 7, payload);
      expect(raw.sublist(0, 4), utf8.encode('VUUP'));
      expect(raw[4], 1);
      expect(raw[5], 3);
      expect(raw.sublist(6, 9), utf8.encode('up1'));
      final view = ByteData.sublistView(raw);
      expect(view.getUint32(9, Endian.big), 7);
      expect(view.getUint32(13, Endian.big), crc32(payload));
      expect(view.getUint32(17, Endian.big), 3);
      expect(raw.sublist(21), payload);
    });

    test('roundtrip VUUP', () {
      final payload = Uint8List.fromList(List.generate(300, (i) => i & 0xFF));
      final frame = decodeVuup(encodeVuup('abc123', 42, payload));
      expect(frame.uploadId, 'abc123');
      expect(frame.partIndex, 42);
      expect(frame.crc32, crc32(payload));
      expect(frame.payload, payload);
    });

    test('roundtrip VUDP', () {
      final frame = decodeVudp(encodeVudp('f1', 2, utf8.encode('xyz')));
      expect(frame.fileId, 'f1');
      expect(frame.partIndex, 2);
      expect(frame.payload, utf8.encode('xyz'));
    });

    test('мусор отклоняется', () {
      expect(
        () => decodeVudp(Uint8List.fromList(utf8.encode('NOPE'))),
        throwsFormatException,
      );
      final raw = encodeVudp('f1', 0, [1, 2, 3]);
      expect(
        () => decodeVudp(Uint8List.sublistView(raw, 0, raw.length - 1)),
        throwsFormatException,
      );
      expect(
        () => decodeVudp(Uint8List.fromList([...raw, 0])),
        throwsFormatException,
      );
    });
  });

  group('MessageContent', () {
    test('text', () {
      expect(MessageContent.text('hi').toWire(), 'hi');
      final c = MessageContent.fromWire('hi');
      expect(c, isA<TextContent>());
    });

    test('image roundtrip', () {
      final wire = MessageContent.image(
        ref: 'f1',
        mime: 'image/jpeg',
        size: 123,
        width: 10,
        height: 20,
        extra: {'caption': 'x'},
      ).toWire();
      expect(wire, {
        'image': {
          'caption': 'x',
          'ref': 'f1',
          'mime': 'image/jpeg',
          'size': 123,
          'width': 10,
          'height': 20,
        },
      });
      final back = MessageContent.fromWire(wire) as ImageContent;
      expect(back.ref, 'f1');
      expect(back.width, 10);
      expect(back.extra, {'caption': 'x'});
    });

    test('video / audio / file', () {
      final v = MessageContent.fromWire({
        'video': {'ref': 'v', 'duration': 12.5},
      });
      expect(v, isA<VideoContent>());
      expect((v as VideoContent).duration, 12.5);

      final a = MessageContent.fromWire({
        'audio': {'ref': 'a', 'duration': 180},
      });
      expect(a, isA<AudioContent>());

      final f = MessageContent.fromWire({
        'file': {'ref': 'f', 'name': 'doc.pdf', 'size': 456},
      });
      expect(f, isA<FileContent>());
      expect((f as FileContent).toWire(), {
        'file': {'ref': 'f', 'name': 'doc.pdf', 'size': 456},
      });
    });

    test('неизвестный content', () {
      expect(MessageContent.fromWire({'x': 1}), isNull);
      expect(MessageContent.fromWire(5), isNull);
    });

    test('imageFrom(UploadedFile)', () {
      final w = MessageContent.imageFrom(
        const UploadedFile(
          fileId: 'f9',
          mime: 'image/png',
          name: 'a.png',
          size: 5,
        ),
      ).toWire();
      expect(w, {
        'image': {'ref': 'f9', 'mime': 'image/png', 'size': 5},
      });
    });
  });
}
