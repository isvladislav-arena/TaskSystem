<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    redirect('projects.php');
}

csrf_check();

$id = (int) (post('id', '0') ?: 0);
if ($id > 0) {
    // ON DELETE SET NULL: задачи проекта останутся без проекта
    $stmt = db()->prepare('DELETE FROM projects WHERE id = ?');
    $stmt->execute([$id]);
    set_flash('success', 'Проект удалён.');
}

redirect('projects.php');
