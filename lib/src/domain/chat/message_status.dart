// Статус не назначен
const int NONE = 0;

// Назначен локальный ID, сообщение в очереди на отправку.
const int QUEUED = 1;

// Передача начата.
const int SENDING = 2;

// Была как минимум одна попытка отправить сообщение.
const int FAILED = 3;

// Доставлено на сервер.
const int SENT = 4;

// Получено клиентом.
const int RECEIVED = 5;

// Прочитано пользователем.
const int READ = 6;

// Сообщение от другого пользователя.
const int TO_ME = 7;
