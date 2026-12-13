// Личные настройки диалога (`desc.private` / `sub.private`): muted, pinned, arch.
// Сервер отдаёт `{muted, pinned, arch}`; для совместимости принимается и `archived`.
class DialogPrefs {
  final bool muted;
  final bool pinned;
  final bool archived;

  const DialogPrefs({
    this.muted = false,
    this.pinned = false,
    this.archived = false,
  });

  static const DialogPrefs none = DialogPrefs();

  static bool _flag(dynamic value) {
    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    if (value is String) {
      return value == 'true' || value == '1';
    }

    return false;
  }

  /// Разобрать private; не-Map (null, строка и т.п.) даёт [none]
  static DialogPrefs fromPrivate(dynamic private) {
    if (private is! Map) {
      return none;
    }

    return DialogPrefs(
      muted: _flag(private['muted']),
      pinned: _flag(private['pinned']),
      archived: _flag(private['arch'] ?? private['archived']),
    );
  }

  /// Тело `desc.private` для `{set}`; передаются только заданные поля
  static Map<String, dynamic> toPrivatePatch({
    bool? muted,
    bool? pinned,
    bool? archived,
  }) {
    return <String, dynamic>{
      'muted': ?muted,
      'pinned': ?pinned,
      'arch': ?archived,
    };
  }

  Map<String, dynamic> toJson() => {
    'muted': muted,
    'pinned': pinned,
    'arch': archived,
  };

  @override
  bool operator ==(Object other) =>
      other is DialogPrefs &&
      other.muted == muted &&
      other.pinned == pinned &&
      other.archived == archived;

  @override
  int get hashCode => Object.hash(muted, pinned, archived);
}
