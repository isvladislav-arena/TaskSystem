<?php
declare(strict_types=1);

/*
 * Установка схемы базы данных и начальных данных.
 * Откройте в браузере один раз:  http://<ваш-сервер>/install.php
 * После установки файл можно удалить.
 */

require_once __DIR__ . '/functions.php';

$pageTitle = 'Установка базы данных';
$done = [];
$errors = [];

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_check();
    try {
        $pdo = db();
        $schema = file_get_contents(__DIR__ . '/../database/schema.sql');
        $seed = file_get_contents(__DIR__ . '/../database/seed.sql');
        if ($schema === false || $seed === false) {
            throw new RuntimeException('Не найдены файлы database/schema.sql и database/seed.sql');
        }
        // Многострочные запросы с ; внутри — разбиваем аккуратно
        $run_sql = function (string $sql) use ($pdo): void {
            $sql = preg_replace('/^\s*--.*$/m', '', $sql);
            $stmts = array_filter(array_map('trim', explode(';', $sql)));
            foreach ($stmts as $st) {
                if ($st !== '') {
                    $pdo->exec($st);
                }
            }
        };
        $run_sql($schema);
        $done[] = 'Таблицы созданы (employees, projects, tasks, task_employees, api_tokens).';

        // Миграция уже существующей базы: поле для фото сотрудника
        $hasPhoto = (int) $pdo->query(
            "SELECT COUNT(*) FROM information_schema.COLUMNS
              WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'employees' AND COLUMN_NAME = 'photo'"
        )->fetchColumn();
        if ($hasPhoto === 0) {
            $pdo->exec("ALTER TABLE employees ADD COLUMN photo VARCHAR(255) NOT NULL DEFAULT ''
                        COMMENT 'Файл фото (photos/<имя>)' AFTER password_hash");
            $done[] = 'В таблицу employees добавлено поле photo.';
        }

        $count = (int) $pdo->query('SELECT COUNT(*) FROM employees')->fetchColumn();
        if ($count === 0) {
            $run_sql($seed);
            $done[] = 'Демонстрационные данные загружены.';
        } else {
            $done[] = 'Демонстрационные данные уже есть — пропускаем загрузку.';
        }
        $done[] = 'Логины по умолчанию: admin/admin123, petrov/petrov123, sidorova/sidorova123, kozlov/kozlov123, smirnova/smirnova123';
    } catch (Throwable $e) {
        $errors[] = $e->getMessage();
    }
}

csrf_token();
?>
<!DOCTYPE html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($pageTitle) ?></title>
<link rel="stylesheet" href="assets/style.css?v=3">
</head>
<body>
<main class="wrap content">
  <div class="card" style="max-width:640px; margin:40px auto;">
    <h1 style="margin-top:0;"><?= e($pageTitle) ?></h1>
    <p class="row-meta">
      Создаёт таблицы employees, projects, tasks, task_employees, api_tokens
      и загружает демонстрационные данные.
      Параметры подключения берутся из config.php (или переменных окружения
      TASK_DB_HOST, TASK_DB_PORT, TASK_DB_NAME, TASK_DB_USER, TASK_DB_PASS).
    </p>
    <?php foreach ($errors as $er): ?>
      <div class="alert alert-error"><?= e($er) ?></div>
    <?php endforeach; ?>
    <?php foreach ($done as $d): ?>
      <div class="alert alert-success"><?= e($d) ?></div>
    <?php endforeach; ?>
    <?php if (!$done): ?>
      <form method="post" action="install.php">
        <?= csrf_field() ?>
        <button class="btn" type="submit">Установить базу данных</button>
      </form>
    <?php else: ?>
      <a class="btn" href="login.php">Перейти ко входу</a>
    <?php endif; ?>
  </div>
</main>
</body>
</html>
