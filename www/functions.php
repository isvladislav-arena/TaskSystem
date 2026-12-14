<?php
declare(strict_types=1);

require_once __DIR__ . '/config.php';

/* ---------- База данных ---------- */

function db(): PDO
{
    static $pdo = null;
    if ($pdo === null) {
        $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=%s', DB_HOST, DB_PORT, DB_NAME, DB_CHARSET);
        $pdo = new PDO($dsn, DB_USER, DB_PASS, [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => false,
        ]);
    }
    return $pdo;
}

/* ---------- Безопасность / утилиты ---------- */

/** Экранирование вывода в HTML */
function e(?string $s): string
{
    return htmlspecialchars((string) $s, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

const CSRF_COOKIE = 'csrf_token';

/**
 * CSRF-токен: одновременно в сессии и в отдельной куке (double submit).
 * Это устойчиво к потере серверной сессии — токен сохраняется, пока жива кука.
 */
function csrf_token(): string
{
    if (session_status() !== PHP_SESSION_ACTIVE) {
        session_start();
    }
    $cookieVal = $_COOKIE[CSRF_COOKIE] ?? '';
    if (is_string($cookieVal) && $cookieVal !== '') {
        // Синхронизируем сессию с кукой
        if (($_SESSION['csrf_token'] ?? '') !== $cookieVal) {
            $_SESSION['csrf_token'] = $cookieVal;
        }
        return $cookieVal;
    }
    $token = bin2hex(random_bytes(32));
    $_SESSION['csrf_token'] = $token;
    if (!headers_sent()) {
        setcookie(CSRF_COOKIE, $token, [
            'expires'  => time() + 7 * 24 * 3600,
            'path'     => '/',
            'samesite' => 'Lax',
        ]);
    }
    return $token;
}

/** Скрытое поле формы с CSRF-токеном */
function csrf_field(): string
{
    return '<input type="hidden" name="csrf_token" value="' . e(csrf_token()) . '">';
}

/** Запрос пришёл с того же хоста (проверка Origin / Referer) */
function request_from_same_host(): bool
{
    $host = strtolower(explode(':', (string) ($_SERVER['HTTP_HOST'] ?? ''))[0]);
    if ($host === '') {
        return false;
    }
    foreach (['HTTP_ORIGIN', 'HTTP_REFERER'] as $key) {
        $url = $_SERVER[$key] ?? '';
        if (!is_string($url) || $url === '') {
            continue;
        }
        $uh = parse_url($url, PHP_URL_HOST);
        if (is_string($uh) && strtolower(explode(':', $uh)[0]) === $host) {
            return true;
        }
    }
    return false;
}

/**
 * Проверка CSRF-токена. Возвращает true, если запрос допустим:
 *  - токен из формы совпал с сессией или кукой (double submit);
 *  - либо не совпал, но запрос пришёл с того же хоста (Origin/Referer).
 */
function csrf_valid(): bool
{
    $token = $_POST['csrf_token'] ?? '';
    if (is_string($token) && $token !== '') {
        if (session_status() !== PHP_SESSION_ACTIVE) {
            session_start();
        }
        $session = $_SESSION['csrf_token'] ?? '';
        $cookie  = $_COOKIE[CSRF_COOKIE] ?? '';
        if (($session !== '' && hash_equals($session, $token))
            || ($cookie !== '' && hash_equals($cookie, $token))) {
            return true;
        }
    }
    return request_from_same_host();
}

/** Проверка CSRF-токена (вызывать в начале обработки POST) */
function csrf_check(): void
{
    if (!csrf_valid()) {
        http_response_code(419);
        exit('Ошибка безопасности: недействительный CSRF-токен. Обновите страницу.');
    }
}

function redirect(string $url): void
{
    header('Location: ' . $url);
    exit;
}

function post(string $key, ?string $default = null): ?string
{
    $v = $_POST[$key] ?? $default;
    return is_string($v) ? trim($v) : $default;
}

function get(string $key, ?string $default = null): ?string
{
    $v = $_GET[$key] ?? $default;
    return is_string($v) ? trim($v) : $default;
}

/* ---------- Сообщения (flash) ---------- */

function set_flash(string $type, string $message): void
{
    if (session_status() !== PHP_SESSION_ACTIVE) {
        session_start();
    }
    $_SESSION['flash'][] = ['type' => $type, 'message' => $message];
}

/** @return array<int,array{type:string,message:string}> */
function take_flash(): array
{
    if (session_status() !== PHP_SESSION_ACTIVE) {
        session_start();
    }
    $flash = $_SESSION['flash'] ?? [];
    unset($_SESSION['flash']);
    return is_array($flash) ? $flash : [];
}

/* ---------- Форматирование ---------- */

function format_date(?string $d): string
{
    if (empty($d) || $d === '0000-00-00') {
        return '—';
    }
    $ts = strtotime($d);
    return $ts ? date('d.m.Y', $ts) : e($d);
}

/**
 * Первый символ строки в верхнем регистре.
 * Работает и без расширения mbstring (запасной вариант через str_replace).
 */
function utf8_char_upper(string $ch): string
{
    if ($ch === '') {
        return '';
    }
    if (function_exists('mb_strtoupper')) {
        return mb_strtoupper($ch, 'UTF-8');
    }
    $lower = ['а', 'б', 'в', 'г', 'д', 'е', 'ё', 'ж', 'з', 'и', 'й', 'к', 'л', 'м',
              'н', 'о', 'п', 'р', 'с', 'т', 'у', 'ф', 'х', 'ц', 'ч', 'ш', 'щ', 'ъ',
              'ы', 'ь', 'э', 'ю', 'я'];
    $upper = ['А', 'Б', 'В', 'Г', 'Д', 'Е', 'Ё', 'Ж', 'З', 'И', 'Й', 'К', 'Л', 'М',
              'Н', 'О', 'П', 'Р', 'С', 'Т', 'У', 'Ф', 'Х', 'Ц', 'Ч', 'Ш', 'Щ', 'Ъ',
              'Ы', 'Ь', 'Э', 'Ю', 'Я'];
    $up = str_replace($lower, $upper, $ch);
    return $up !== '' ? $up : $ch;
}

/** Первый символ слова (без mbstring) */
function utf8_first_char(string $word): string
{
    if (function_exists('mb_substr')) {
        return mb_substr($word, 0, 1, 'UTF-8');
    }
    return preg_match('/^./us', $word, $m) ? $m[0] : '';
}

/** «Фамилия И.О.» из полного Ф.И.О. */
function initials_name(?string $full): string
{
    $full = trim((string) $full);
    if ($full === '') {
        return '';
    }
    $parts = preg_split('/\\s+/u', $full);
    if ($parts === false) {
        $parts = preg_split('/\\s+/', $full);
    }
    $parts = array_values(array_filter($parts, static fn($w) => $w !== ''));
    if (!$parts) {
        return '';
    }
    $surname = array_shift($parts);
    $initials = '';
    foreach ($parts as $w) {
        $ch = utf8_first_char($w);
        if ($ch !== '') {
            $initials .= utf8_char_upper($ch) . '.';
        }
    }
    return $initials !== '' ? $surname . ' ' . $initials : $surname;
}

/** Список Ф.И.О. через запятую -> «Фамилия И.О.», «Фамилия И.О.» */
function initials_list(?string $csv): string
{
    $csv = trim((string) $csv);
    if ($csv === '') {
        return '';
    }
    $out = [];
    foreach (explode(',', $csv) as $name) {
        $n = initials_name($name);
        if ($n !== '') {
            $out[] = $n;
        }
    }
    return implode(', ', $out);
}

/** Инициалы для аватара (например «ПП») */
function avatar_initials(?string $full): string
{
    $full = trim((string) $full);
    if ($full === '') {
        return '?';
    }
    $parts = preg_split('/\\s+/u', $full);
    if ($parts === false) {
        $parts = preg_split('/\\s+/', $full);
    }
    $parts = array_values(array_filter($parts, static fn($w) => $w !== ''));
    $out = '';
    foreach (array_slice($parts, 0, 2) as $w) {
        $ch = utf8_first_char($w);
        if ($ch !== '') {
            $out .= utf8_char_upper($ch);
        }
    }
    return $out !== '' ? $out : '?';
}

/** Путь к фото сотрудника или null */
function employee_photo_url(array $emp): ?string
{
    $f = (string) ($emp['photo'] ?? '');
    if ($f !== '' && is_file(__DIR__ . '/photos/' . $f)) {
        return 'photo.php?f=' . rawurlencode($f)
            . '&v=' . substr(md5_file(__DIR__ . '/photos/' . $f), 0, 6);
    }
    return null;
}

function priority_label(string $p): string
{
    return [
        'low'      => 'Низкий',
        'medium'   => 'Средний',
        'high'     => 'Высокий',
        'critical' => 'Критический',
    ][$p] ?? $p;
}

/** Класс CSS для бейджа приоритета */
function priority_class(string $p): string
{
    return [
        'low'      => 'badge-low',
        'medium'   => 'badge-medium',
        'high'     => 'badge-high',
        'critical' => 'badge-critical',
    ][$p] ?? 'badge-medium';
}

/** Задача просрочена: срок прошёл, а выполнение < 100% */
function is_overdue(array $task): bool
{
    return !empty($task['deadline_plan'])
        && $task['deadline_plan'] < date('Y-m-d')
        && (int) $task['progress'] < 100;
}
