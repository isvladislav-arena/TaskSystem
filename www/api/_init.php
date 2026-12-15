<?php
declare(strict_types=1);

/* Общая часть REST API для мобильного приложения */

require_once __DIR__ . '/../functions.php';
require_once __DIR__ . '/../auth.php';

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Authorization, X-Api-Token, Content-Type');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function json_ok($data): void
{
    echo json_encode(['ok' => true, 'data' => $data], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function json_err(string $message, int $code = 400): void
{
    http_response_code($code);
    echo json_encode(['ok' => false, 'error' => $message], JSON_UNESCAPED_UNICODE);
    exit;
}

/**
 * Токен из запроса.
 * Некоторые конфигурации Apache + PHP-FPM/CGI не передают заголовок
 * Authorization в PHP (он не попадает в $_SERVER['HTTP_AUTHORIZATION']),
 * поэтому проверяем несколько источников, включая X-Api-Token.
 */
function bearer_token(): string
{
    $candidates = [
        $_SERVER['HTTP_AUTHORIZATION'] ?? '',
        $_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '',
        $_SERVER['HTTP_X_API_TOKEN'] ?? '',
    ];
    if (function_exists('getallheaders')) {
        $all = getallheaders();
        if (is_array($all)) {
            foreach ($all as $name => $value) {
                $lower = strtolower((string) $name);
                if ($lower === 'authorization' || $lower === 'x-api-token') {
                    $candidates[] = (string) $value;
                }
            }
        }
    }
    foreach ($candidates as $auth) {
        $auth = trim((string) $auth);
        if ($auth === '') {
            continue;
        }
        if (preg_match('/^Bearer\s+(.+)$/i', $auth, $m)) {
            return trim($m[1]);
        }
        // X-Api-Token приходит без префикса Bearer
        if (preg_match('/^[0-9a-fA-F]{16,}$/', $auth)) {
            return $auth;
        }
    }
    return '';
}

/** Текущий сотрудник по Bearer-токену */
function api_employee(): array
{
    $token = bearer_token();
    if ($token === '') {
        // Диагностика: какие HTTP-заголовки реально дошли до PHP
        $keys = array_values(preg_grep('/^HTTP_/i', array_keys($_SERVER)) ?: []);
        http_response_code(401);
        echo json_encode([
            'ok' => false,
            'error' => 'Требуется авторизация (Bearer token)',
            'debug' => ['sapi' => PHP_SAPI, 'http_keys' => $keys],
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }
    $stmt = db()->prepare(
        'SELECT e.id, e.full_name, e.position, e.phone, e.email, e.login
           FROM api_tokens t JOIN employees e ON e.id = t.employee_id
          WHERE t.token = ? AND t.expires_at > NOW()'
    );
    $stmt->execute([$token]);
    $emp = $stmt->fetch();
    if (!$emp) {
        json_err('Недействительный или просроченный токен', 401);
    }
    return $emp;
}

function read_json_body(): array
{
    $input = json_decode(file_get_contents('php://input'), true);
    if (!is_array($input)) {
        json_err('Некорректный JSON в теле запроса');
    }
    return $input;
}
