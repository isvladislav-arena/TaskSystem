<?php
declare(strict_types=1);

require_once __DIR__ . '/_init.php';

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    json_err('Метод не поддерживается', 405);
}

$input = read_json_body();
$login = trim((string) ($input['login'] ?? ''));
$password = (string) ($input['password'] ?? '');

if ($login === '' || $password === '') {
    json_err('Введите логин и пароль');
}

$emp = try_login($login, $password);
if (!$emp) {
    json_err('Неверный логин или пароль', 401);
}

// Токен на 30 дней
$token = bin2hex(random_bytes(32));
$stmt = db()->prepare(
    'INSERT INTO api_tokens (token, employee_id, expires_at) VALUES (?, ?, DATE_ADD(NOW(), INTERVAL 30 DAY))'
);
$stmt->execute([$token, (int) $emp['id']]);

json_ok([
    'token'    => $token,
    'expires'  => '30 дней',
    'employee' => [
        'id'       => (int) $emp['id'],
        'full_name'=> $emp['full_name'],
        'position' => $emp['position'],
        'phone'    => $emp['phone'],
        'email'    => $emp['email'],
        'login'    => $emp['login'],
    ],
]);
