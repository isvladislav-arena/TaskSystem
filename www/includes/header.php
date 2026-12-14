<?php
declare(strict_types=1);
require_once __DIR__ . '/../auth.php';
$current = current_employee();
$pageTitle = $pageTitle ?? 'Система учёта задач';
$flash = take_flash();
?>
<!DOCTYPE html>
<html lang="ru">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title><?= e($pageTitle) ?></title>
<link rel="stylesheet" href="assets/style.css?v=4">
</head>
<body>
<header class="topbar">
  <div class="wrap topbar-inner">
    <a class="brand" href="index.php">
      <img class="brand-logo" src="assets/logo.svg" alt="Телрос">
      <span class="brand-text">ЗАДАЧИ</span>
    </a>
    <?php if ($current): ?>
    <nav class="nav">
      <a href="index.php" class="<?= basename($_SERVER['PHP_SELF']) === 'index.php' ? 'active' : '' ?>">Сводка</a>
      <a href="tasks.php" class="<?= basename($_SERVER['PHP_SELF']) === 'tasks.php' ? 'active' : '' ?>">Задачи</a>
      <a href="projects.php" class="<?= basename($_SERVER['PHP_SELF']) === 'projects.php' ? 'active' : '' ?>">Проекты</a>
      <a href="employees.php" class="<?= basename($_SERVER['PHP_SELF']) === 'employees.php' ? 'active' : '' ?>">Сотрудники</a>
    </nav>
    <div class="user-box">
      <span class="user-name" title="<?= e($current['position']) ?>"><?= e($current['full_name']) ?></span>
      <a href="logout.php" class="btn btn-ghost">Выйти</a>
    </div>
    <?php endif; ?>
  </div>
</header>

<main class="wrap content">
  <?php foreach ($flash as $f): ?>
    <div class="alert alert-<?= e($f['type']) ?>"><?= e($f['message']) ?></div>
  <?php endforeach; ?>
