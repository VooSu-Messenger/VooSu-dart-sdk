import 'package:test/test.dart';
import 'package:voosu_sdk/src/domain/client_update.dart';

void main() {
  test('equal to min and latest -> current', () {
    final p = ClientUpdatePolicy.from(
      clientBuild: 1,
      minBuild: 1,
      latestBuild: 1,
    );
    expect(p.kind, ClientUpdateKind.current);
  });

  test('below minBuild -> required', () {
    final p = ClientUpdatePolicy.from(
      clientBuild: 1,
      minBuild: 2,
      latestBuild: 10,
    );
    expect(p.isRequired, isTrue);
  });

  test('between min and latest -> recommended', () {
    final p = ClientUpdatePolicy.from(
      clientBuild: 5,
      minBuild: 2,
      latestBuild: 10,
    );
    expect(p.isRecommended, isTrue);
  });

  test('at latestBuild -> current', () {
    final p = ClientUpdatePolicy.from(
      clientBuild: 10,
      minBuild: 2,
      latestBuild: 10,
    );
    expect(p.kind, ClientUpdateKind.current);
  });
}
