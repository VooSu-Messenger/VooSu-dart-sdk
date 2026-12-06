// Это числовое значение представляет флаг режима доступа `N` или `n`
const int NONE = 0x00;

// Это числовое значение представляет флаг режима доступа `J`
const int JOIN = 0x01;

// Это числовое значение представляет флаг режима доступа `R`
const int READ = 0x02;

// Это числовое значение представляет флаг режима доступа `W`
const int WRITE = 0x04;

// Это числовое значение представляет флаг режима доступа `P`
const int PRES = 0x08;

// Это числовое значение представляет флаг режима доступа `A`
const int APPROVE = 0x10;

// Это числовое значение представляет флаг режима доступа `S`
const int SHARE = 0x20;

// Это числовое значение представляет флаг режима доступа `D`
const int DELETE = 0x40;

// Это числовое значение представляет флаг режима доступа `O`
const int OWNER = 0x80;

// Это числовое значение представляет флаг режима доступа `invalid`
const int INVALID = 0x100000;

// Битовая маска для проверки режимов доступа
const int AccessModePermissionsBITMASK =
    JOIN | READ | WRITE | PRES | APPROVE | SHARE | DELETE | OWNER;

// Контроль доступа в основном полезен для групповых чатов.
// Для `me` и P2P его применение ограничено presence и запретом начинать P2P-разговоры
class AccessMode {
  // Права, выданные пользователю администратором чата
  late int _given;

  // Желаемые права пользователя
  late int _want;

  // Комбинация want и given
  late int mode;

  int operator [](Object other) {
    switch (other) {
      case 'mode':
        return mode;
      case 'want':
        return _want;
      case 'given':
        return _given;
      default:
        return 0;
    }
  }

  // Создать новый экземпляр, передав `AccessMode` или `Map<String, dynamic>`
  AccessMode(dynamic acs) {
    if (acs != null) {
      _given = acs['given'] is int
          ? acs['given']
          : AccessMode.decode(acs['given']);
      _want = acs['want'] is int ? acs['want'] : AccessMode.decode(acs['want']);

      if (acs['mode'] != null) {
        if (acs['mode'] is int) {
          mode = acs['mode'];
        } else {
          mode = AccessMode.decode(acs['mode']) ?? 0;
        }
      } else {
        mode = _given & _want;
      }
    }
  }

  // Декодирует строковый режим доступа в целое число
  static int? decode(dynamic mode) {
    if (mode == null) {
      return null;
    } else if (mode is int) {
      return mode & AccessModePermissionsBITMASK;
    } else if (mode == 'N' || mode == 'n') {
      return NONE;
    }

    var bitmask = {
      'J': JOIN,
      'R': READ,
      'W': WRITE,
      'P': PRES,
      'A': APPROVE,
      'S': SHARE,
      'D': DELETE,
      'O': OWNER,
    };

    var m0 = NONE;

    if (mode != null) {
      for (var i = 0; i < mode.length; i++) {
        var bit = bitmask[mode[i].toUpperCase()];
        if (bit == null) {
          // Нераспознанный бит, пропустить.
          continue;
        }
        m0 |= bit;
      }
    }

    return m0;
  }

  // Декодирует целочисленный режим доступа в строку
  static String? encode(int val) {
    if (val == INVALID) {
      return null;
    } else if (val == NONE) {
      return 'N';
    }

    final bitmask = ['J', 'R', 'W', 'P', 'A', 'S', 'D', 'O'];
    final buffer = StringBuffer();

    for (var i = 0; i < bitmask.length; i++) {
      if ((val & (1 << i)) != 0) {
        buffer.write(bitmask[i]);
      }
    }

    return buffer.toString();
  }

  // Обновляет режим новыми выданными правами
  static int update(int val, String upd) {
    var action = upd[0];

    if (action == '+' || action == '-') {
      var val0 = val;

      // Разбить дельта-строку вида '+ABC-DEF+Z' на массив частей, включая + и -
      var parts = upd.split(RegExp(r'([-+])'));
      var actions = upd.split(RegExp(r'\w+'));

      actions = actions.where((value) {
        return value != '';
      }).toList();

      parts = parts.where((value) {
        return value != '';
      }).toList();

      for (var i = 0; i < parts.length; i++) {
        var action = actions[i];
        var m0 = AccessMode.decode(parts[i]);
        if (m0 == INVALID) {
          return val;
        }

        if (m0 == null) {
          continue;
        }

        if (action == '+') {
          val0 |= m0;
        } else if (action == '-') {
          val0 &= ~m0;
        }
      }
      val = val0;
    } else {
      // Строка - явное новое значение 'ABC', а не дельта
      var val0 = AccessMode.decode(upd);
      if (val0 != INVALID) {
        val = val0 ?? 0;
      }
    }

    return val;
  }

  // Получить разницу двух режимов
  static int diff(dynamic a1, dynamic a2) {
    var a1d = AccessMode.decode(a1) ?? 0;
    var a2d = AccessMode.decode(a2) ?? 0;

    if (a1d == INVALID || a2d == INVALID) {
      return INVALID;
    }
    return a1d & ~a2d;
  }

  // Возвращает true, если у AccessMode есть флаг x
  //
  // side: `mode` / `want` / `given`
  static bool checkFlag(AccessMode val, String? side, int flag) {
    side ??= 'mode';
    var found = ['given', 'want', 'mode'].where((s) {
      return s == side;
    }).toList();

    if (found.isNotEmpty) {
      return ((val[side] & flag) != 0);
    }

    throw Exception('Неверный компонент AccessMode "$side"');
  }

  // Возвращает закодированный `mode`
  String? getMode() {
    return AccessMode.encode(mode);
  }

  AccessMode setMode(dynamic mode) {
    this.mode = AccessMode.decode(mode) ?? 0;
    return this;
  }

  AccessMode updateMode(String update) {
    mode = AccessMode.update(mode, update);
    return this;
  }

  // Возвращает закодированный `given`
  String? getGiven() {
    return AccessMode.encode(_given);
  }

  AccessMode setGiven(dynamic given) {
    _given = AccessMode.decode(given) ?? 0;
    return this;
  }

  AccessMode updateGiven(String update) {
    _given = AccessMode.update(_given, update);
    return this;
  }

  // Возвращает закодированный `want`
  String? getWant() {
    return AccessMode.encode(_want);
  }

  AccessMode setWant(dynamic want) {
    _want = AccessMode.decode(want) ?? 0;
    return this;
  }

  AccessMode updateWant(String update) {
    _want = AccessMode.update(_want, update);
    return this;
  }

  // Что пользователь `want`, но что не `given`
  String? getMissing() {
    return AccessMode.encode(_want & ~_given);
  }

  // Какое право `given`, но пользователь его не `want`
  String? getExcessive() {
    return AccessMode.encode(_given & ~_want);
  }

  AccessMode updateAll(AccessMode? val) {
    if (val != null) {
      var g = val.getGiven();
      if (g != null) {
        updateGiven(g);
      }

      var w = val.getWant();
      if (w != null) {
        updateWant(w);
      }
      mode = _given & _want;
    }
    return this;
  }

  bool isOwner(String side) {
    return AccessMode.checkFlag(this, side, OWNER);
  }

  bool isPresencer(String? side) {
    return AccessMode.checkFlag(this, side, PRES);
  }

  bool isMuted(String? side) {
    return !isPresencer(side);
  }

  // Может ли этот пользователь подписаться на чат?
  bool isJoiner(String side) {
    return AccessMode.checkFlag(this, side, JOIN);
  }

  bool isReader(String side) {
    return AccessMode.checkFlag(this, side, READ);
  }

  bool isWriter(String side) {
    return AccessMode.checkFlag(this, side, WRITE);
  }

  bool isApprover(String side) {
    return AccessMode.checkFlag(this, side, APPROVE);
  }

  bool isAdmin(String side) {
    return isOwner(side) || isApprover(side);
  }

  bool isSharer(String side) {
    return isAdmin(side) || AccessMode.checkFlag(this, side, SHARE);
  }

  bool isDeleter(String side) {
    return AccessMode.checkFlag(this, side, DELETE);
  }

  @override
  String toString() {
    return '{"mode": "${AccessMode.encode(mode) ?? 'invalid'}", "given": "${AccessMode.encode(_given) ?? 'invalid'}", "want": "${AccessMode.encode(_want) ?? 'invalid'}"}';
  }

  Map<String, String> jsonHelper() {
    return {
      'mode': AccessMode.encode(mode) ?? 'invalid',
      'given': AccessMode.encode(_given) ?? 'invalid',
      'want': AccessMode.encode(_want) ?? 'invalid',
    };
  }
}
