// Настройки, заданные для библиотеки
class AppSettings {
  // Текущее значение локально выданного seqId, используется для ожидающих сообщений
  final int localSeqId;

  // Код сетевой ошибки по умолчанию
  final int networkError;

  // Период сборки мусора неразрешённых Future
  final int expireFuturesPeriod;

  // Отклонять неразрешённые Future по истечении этого числа миллисекунд
  final int expireFuturesTimeout;

  AppSettings(
    this.localSeqId,
    this.networkError,
    this.expireFuturesPeriod,
    this.expireFuturesTimeout,
  );
}
