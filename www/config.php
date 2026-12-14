<?php
declare(strict_types=1);

/*
 * Параметры подключения к базе данных MySQL.
 * Значения можно переопределить переменными окружения:
 *   TASK_DB_HOST, TASK_DB_PORT, TASK_DB_NAME, TASK_DB_USER, TASK_DB_PASS
 */
/**
 * Значение из переменной окружения, если она задана (даже пустое),
 * иначе — значение по умолчанию.
 */
function db_config(string $name, string $default): string
{
    $v = getenv($name);
    return $v !== false ? $v : $default;
}

define('DB_HOST', db_config('TASK_DB_HOST', '195.208.92.81'));
define('DB_PORT', (int) db_config('TASK_DB_PORT', '3306'));
define('DB_NAME', db_config('TASK_DB_NAME', 'task_system'));
define('DB_USER', db_config('TASK_DB_USER', 'telros'));
define('DB_PASS', db_config('TASK_DB_PASS', 'PromTeh-26'));
define('DB_CHARSET', 'utf8mb4');

/*
 * Стабильные сессии: своё хранилище и долгий срок жизни.
 * Настройки должны быть заданы до session_start().
 */
if (session_status() !== PHP_SESSION_ACTIVE) {
    $sessDir = __DIR__ . '/sessions';
    if (!is_dir($sessDir)) {
        @mkdir($sessDir, 0770, true);
    }
    if (is_dir($sessDir) && is_writable($sessDir)) {
        ini_set('session.save_path', $sessDir);
    }
    ini_set('session.gc_maxlifetime', '604800');   // сессии живут 7 дней
    ini_set('session.cookie_lifetime', '604800');  // и кука сессии — 7 дней
    ini_set('session.cookie_samesite', 'Lax');
    ini_set('session.cookie_path', '/');
}
