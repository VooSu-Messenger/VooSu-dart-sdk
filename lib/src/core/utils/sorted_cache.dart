// Sorted cache - менеджер кэша для отсортированных данных
class SortedCache<T> {
  // Данные будут храниться здесь
  List<T> buffer = [];

  // Эта функция будет использоваться для сортировки элементов
  final int Function(T, T) compare;

  // Обеспечить уникальность элементов: при конфликте заменить существующий элемент новым
  final bool unique;

  // Создаёт новый экземпляр Sorted cache
  SortedCache(this.compare, this.unique);

  // Найти индекс ближайшего элемента
  dynamic findNearest(T element, List<T> array, bool exact) {
    var diff = 0;
    var start = 0;
    var pivot = 0;
    var found = false;
    var end = array.length - 1;

    while (start <= end) {
      pivot = ((start + end) / 2).roundToDouble().toInt();
      diff = compare(array[pivot], element);
      if (diff < 0) {
        start = pivot + 1;
      } else if (diff > 0) {
        end = pivot - 1;
      } else {
        found = true;
        break;
      }
    }

    if (found) {
      return {'idx': pivot, 'exact': true};
    }

    if (exact) {
      return {'idx': -1};
    }

    // Не точное совпадение - точка вставки
    return {'idx': diff < 0 ? pivot + 1 : pivot};
  }

  // Вставить элемент в отсортированный массив
  List<T> insertSorted(T element, List<T> array) {
    var found = findNearest(element, array, false);
    final int idx = found['idx'];
    if (idx >= 0 && idx <= array.length) {
      if (idx < array.length && found['exact'] == true && unique) {
        // заменить элемент
        array[idx] = element;
      } else {
        array.insert(idx, element);
      }
      
    } else {
      array.add(element);
    }

    return array;
  }

  // Получить элемент в заданной позиции
  T getAt(int at) {
    return buffer[at];
  }

  // Удобный метод получения последнего элемента буфера
  T getLast() {
    return buffer.last;
  }

  // Добавить новые элементы в буфер
  void put(List<T> elements) {
    for (var insert in elements) {
      insertSorted(insert, buffer);
    }
  }

  // Удалить элемент в заданной позиции
  T deleteAt(int at) {
    return buffer.removeAt(at);
  }

  // Удалить элементы между двумя позициями
  void deleteRange(int since, int before) {
    return buffer.removeRange(since, before);
  }

  // Вернуть число элементов, хранящихся в буфере
  int get length {
    return buffer.length;
  }

  // Сбросить буфер, отбросив все элементы
  void reset() {
    buffer = [];
  }

  // Применить заданную функцию `callback` ко всем элементам буфера
  void forEach(Function(T, int) callback, int? startIndex, int? beforeIdx) {
    startIndex = startIndex ?? 0;
    beforeIdx = beforeIdx ?? buffer.length;
    for (var i = startIndex; i < beforeIdx; i++) {
      callback(buffer[i], i);
    }
  }

  // Найти элемент в буфере с помощью функции сравнения буфера
  int find(T element, bool nearest) {
    var found = findNearest(element, buffer, !nearest);
    return found['idx'];
  }
}
