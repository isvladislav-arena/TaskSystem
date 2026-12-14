<?php
declare(strict_types=1);

/* Общая часть REST API для мобильного приложения */

require_once __DIR__ . '/../functions.php';
require_once __DIR__ . '/../auth.php';

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Headers: Authorization, Content-Type');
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

/** Текущий сотрудник по Bearer-токену */
function api_employee(): array
{
    $auth = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
    if (!preg_match('/^Bearer\s+(.+)$/i', $auth, $m)) {
        json_err('Требуется авторизация (Bearer token)', 401);
    }
    $stmt = db()->prepare(
        'SELECT e.id, e.full_name, e.position, e.phone, e.email, e.login
           FROM api_tokens t JOIN employees e ON e.id = t.employee_id
          WHERE t.token = ? AND t.expires_at > NOW()'
    );
    $stmt->execute([trim($m[1])]);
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
