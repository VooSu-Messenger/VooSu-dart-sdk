enum ClientUpdateKind { current, recommended, required }

class ClientUpdatePolicy {
  const ClientUpdatePolicy({
    required this.kind,
    required this.minBuild,
    required this.latestBuild,
  });

  static const current = ClientUpdatePolicy(
    kind: ClientUpdateKind.current,
    minBuild: 0,
    latestBuild: 0,
  );

  final ClientUpdateKind kind;
  final int minBuild;
  final int latestBuild;

  bool get isRequired => kind == ClientUpdateKind.required;
  bool get isRecommended => kind == ClientUpdateKind.recommended;

  @override
  bool operator ==(Object other) =>
      other is ClientUpdatePolicy &&
      other.kind == kind &&
      other.minBuild == minBuild &&
      other.latestBuild == latestBuild;

  @override
  int get hashCode => Object.hash(kind, minBuild, latestBuild);

  factory ClientUpdatePolicy.from({
    required int clientBuild,
    required int minBuild,
    required int latestBuild,
  }) {
    final kind = clientBuild < minBuild
        ? ClientUpdateKind.required
        : clientBuild < latestBuild
        ? ClientUpdateKind.recommended
        : ClientUpdateKind.current;
    return ClientUpdatePolicy(
      kind: kind,
      minBuild: minBuild,
      latestBuild: latestBuild,
    );
  }
}

class ClientUpdateRequired implements Exception {
  ClientUpdateRequired(this.policy);

  final ClientUpdatePolicy policy;

  @override
  String toString() => 'нужно обновить приложение';
}
