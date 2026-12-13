import 'package:test/test.dart';
import 'package:voosu_sdk/voosu_sdk.dart';

void main() {
  test('Dialog: private muted/pinned/arch', () {
    final d = Dialog.fromMessage({
      'topic': 'p2p_x',
      'private': {'muted': true, 'pinned': true, 'arch': false},
    });
    expect(d.isMuted, isTrue);
    expect(d.isPinned, isTrue);
    expect(d.isArchived, isFalse);

    final alt = Dialog.fromMessage({
      'private': {'archived': true},
    });
    expect(alt.isArchived, isTrue);
    expect(Dialog().prefs, DialogPrefs.none);
  });

  test('DialogPrefs.toPrivatePatch: только заданные поля', () {
    expect(DialogPrefs.toPrivatePatch(muted: true), {'muted': true});
    expect(DialogPrefs.toPrivatePatch(archived: false), {'arch': false});
  });

  test('DataMessage: head сохраняется', () {
    final data = DataMessage.fromMessage({
      'topic': 'p2p_x',
      'seq': 3,
      'content': {'text': 'hi'},
      'head': {'reply': 2, 'edit': 1},
    });
    expect(data.head, {'reply': 2, 'edit': 1});
  });

  test('Dialog.lastSeen: public.ls / public.seen', () {
    final p2p = Dialog.fromMessage({
      'public': {'ls': '2026-01-02T03:04:05Z'},
    });
    expect(p2p.lastSeen, DateTime.parse('2026-01-02T03:04:05Z'));

    final user = Dialog.fromMessage({
      'public': {'seen': '2026-02-03T04:05:06Z'},
    });
    expect(user.lastSeen, DateTime.parse('2026-02-03T04:05:06Z'));
  });

  test('PresMessage.ls и InfoMessage.ts', () {
    final pres = PresMessage.fromMessage({
      'what': 'off',
      'src': 'p2p_x',
      'ls': '2026-01-02T03:04:05Z',
    });
    expect(pres.ls, DateTime.parse('2026-01-02T03:04:05Z'));

    final info = InfoMessage.fromMessage({
      'topic': 'p2p_x',
      'from': 'usr1',
      'what': 'read',
      'seq': 5,
      'ts': '2026-01-02T03:04:05Z',
    });
    expect(info.what, 'read');
    expect(info.ts, isNotNull);
  });
}
