<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    redirect('employees.php');
}

csrf_check();

$id = (int) (post('id', '0') ?: 0);
if ($id > 0) {
    // Нельзя удалить собственную учётную запись
    $current = current_employee();
    if ($current && $id === (int) $current['id']) {
        set_flash('error', 'Нельзя удалить учётную запись, под которой вы вошли.');
    } else {
        // Удаляем файл фото
        $p = db()->prepare('SELECT photo FROM employees WHERE id = ?');
        $p->execute([$id]);
        $photo = (string) ($p->fetchColumn() ?: '');
        if ($photo !== '' && is_file(__DIR__ . '/photos/' . $photo)) {
            @unlink(__DIR__ . '/photos/' . $photo);
        }
        $stmt = db()->prepare('DELETE FROM employees WHERE id = ?');
        $stmt->execute([$id]);
        set_flash('success', 'Сотрудник удалён.');
    }
}

redirect('employees.php');
