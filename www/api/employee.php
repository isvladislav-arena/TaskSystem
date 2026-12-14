<?php
declare(strict_types=1);

require_once __DIR__ . '/_init.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    json_err('Метод не поддерживается', 405);
}

$emp = api_employee();

$cnt = db()->prepare(
    'SELECT COUNT(*) FROM task_employees WHERE employee_id = ?'
);
$cnt->execute([$emp['id']]);

json_ok([
    'id'        => (int) $emp['id'],
    'full_name' => $emp['full_name'],
    'position'  => $emp['position'],
    'phone'     => $emp['phone'],
    'email'     => $emp['email'],
    'login'     => $emp['login'],
    'tasks_total' => (int) $cnt->fetchColumn(),
]);
