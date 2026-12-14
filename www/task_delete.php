<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    redirect('tasks.php');
}

csrf_check();

$id = (int) (post('id', '0') ?: 0);
if ($id > 0) {
    $stmt = db()->prepare('DELETE FROM tasks WHERE id = ?');
    $stmt->execute([$id]);
    set_flash('success', 'Задача удалена.');
}

redirect('tasks.php');
