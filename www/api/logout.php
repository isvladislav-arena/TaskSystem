<?php
declare(strict_types=1);

require_once __DIR__ . '/_init.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_err('Метод не поддерживается', 405);
}

$auth = $_SERVER['HTTP_AUTHORIZATION'] ?? '';
if (preg_match('/^Bearer\s+(.+)$/i', $auth, $m)) {
    $stmt = db()->prepare('DELETE FROM api_tokens WHERE token = ?');
    $stmt->execute([trim($m[1])]);
}

json_ok(['message' => 'Выход выполнен']);
