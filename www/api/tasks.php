<?php
declare(strict_types=1);

require_once __DIR__ . '/_init.php';

if ($_SERVER['REQUEST_METHOD'] !== 'GET') {
    json_err('Метод не поддерживается', 405);
}

$emp = api_employee();

// Одна задача по id
$id = isset($_GET['id']) ? (int) $_GET['id'] : 0;

$taskSql = 'SELECT t.id, t.name, t.date_created, t.deadline_plan, t.deadline_fact,
                   t.description, t.priority, t.progress, p.name AS project_name,
                   (SELECT GROUP_CONCAT(e.full_name ORDER BY e.full_name SEPARATOR ", ")
                      FROM task_employees te JOIN employees e ON e.id = te.employee_id
                     WHERE te.task_id = t.id) AS employees
              FROM tasks t LEFT JOIN projects p ON p.id = t.project_id
             WHERE EXISTS (SELECT 1 FROM task_employees te
                            WHERE te.task_id = t.id AND te.employee_id = ?)';

if ($id > 0) {
    $stmt = db()->prepare($taskSql . ' AND t.id = ?');
    $stmt->execute([$emp['id'], $id]);
    $task = $stmt->fetch();
    if (!$task) {
        json_err('Задача не найдена', 404);
    }
    json_ok($task);
}

// Фильтр по статусу: active | done | all
$status = (string) ($_GET['status'] ?? 'all');
$orderBy = 'FIELD(t.priority, "critical", "high", "medium", "low"),
            t.deadline_plan IS NULL, t.deadline_plan ASC, t.id DESC';

if ($status === 'active') {
    $taskSql .= ' AND t.progress < 100';
} elseif ($status === 'done') {
    $taskSql .= ' AND t.progress >= 100';
}

$stmt = db()->prepare($taskSql . ' ORDER BY ' . $orderBy . ' LIMIT 300');
$stmt->execute([$emp['id']]);
$tasks = $stmt->fetchAll();

// Приводим типы
foreach ($tasks as &$t) {
    $t['id'] = (int) $t['id'];
    $t['progress'] = (int) $t['progress'];
    $t['overdue'] = !empty($t['deadline_plan'])
        && $t['deadline_plan'] < date('Y-m-d') && $t['progress'] < 100;
}
unset($t);

json_ok([
    'employee_id' => (int) $emp['id'],
    'count'       => count($tasks),
    'tasks'       => $tasks,
]);
