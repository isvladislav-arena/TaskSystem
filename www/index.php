<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
$emp = require_auth();

$pageTitle = 'Сводка';

// Сводная статистика
$stats = db()->query(
    'SELECT
        COUNT(*) AS total,
        SUM(progress >= 100) AS done,
        SUM(progress < 100) AS active,
        SUM(deadline_plan IS NOT NULL AND deadline_plan < CURDATE() AND progress < 100) AS overdue
     FROM tasks'
)->fetch();

$cnt = function (string $sql): int {
    return (int) db()->query($sql)->fetchColumn();
};

$counts = [
    'projects'   => $cnt('SELECT COUNT(*) FROM projects'),
    'employees'  => $cnt('SELECT COUNT(*) FROM employees'),
];

// Просроченные и ближайшие задачи
$overdueTasks = db()->query(
    'SELECT * FROM v_tasks
      WHERE deadline_plan IS NOT NULL AND deadline_plan < CURDATE() AND progress < 100
      ORDER BY deadline_plan ASC LIMIT 5'
)->fetchAll();

$upcomingTasks = db()->query(
    'SELECT * FROM v_tasks
      WHERE progress < 100 AND (deadline_plan IS NULL OR deadline_plan >= CURDATE())
      ORDER BY priority = "critical" DESC, deadline_plan IS NULL, deadline_plan ASC LIMIT 5'
)->fetchAll();

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1>Сводка</h1>
    <div class="sub">Здравствуйте, <?= e($emp['full_name']) ?>. Сводка по задачам компании.</div>
  </div>
  <a href="task_form.php" class="btn btn-accent">+ Добавить задачу</a>
</div>

<div class="stats">
  <div class="stat"><div class="num"><?= (int) $stats['total'] ?></div><div class="lbl">Всего задач</div></div>
  <div class="stat stat-ok"><div class="num"><?= (int) $stats['done'] ?></div><div class="lbl">Выполнено</div></div>
  <div class="stat"><div class="num"><?= (int) $stats['active'] ?></div><div class="lbl">В работе</div></div>
  <div class="stat stat-danger"><div class="num"><?= (int) $stats['overdue'] ?></div><div class="lbl">Просрочено</div></div>
  <div class="stat"><div class="num"><?= $counts['projects'] ?></div><div class="lbl">Проектов</div></div>
  <div class="stat"><div class="num"><?= $counts['employees'] ?></div><div class="lbl">Сотрудников</div></div>
</div>

<div class="card">
  <h3 style="margin-bottom:12px;">Просроченные задачи</h3>
  <?php if (!$overdueTasks): ?>
    <div class="empty">Просроченных задач нет 🎉</div>
  <?php else: ?>
    <table class="tbl">
      <thead><tr><th>Задача</th><th>Проект</th><th class="c">Срок (план)</th><th class="c">Прогресс</th><th class="c">Ответственные</th></tr></thead>
      <tbody>
      <?php foreach ($overdueTasks as $t): ?>
        <tr>
          <td><a class="row-title" href="task_view.php?id=<?= (int) $t['id'] ?>"><?= e($t['name']) ?></a></td>
          <td><?= e($t['project_name'] ?? '—') ?></td>
          <td class="c"><span class="badge badge-overdue">просрочено · <?= format_date($t['deadline_plan']) ?></span></td>
          <td class="c">
            <div style="display:flex; align-items:center; justify-content:center; gap:8px;">
              <div class="progress" style="width:80px;"><i style="width:<?= (int) $t['progress'] ?>%"></i></div>
              <span class="row-meta nowrap"><?= (int) $t['progress'] ?>%</span>
            </div>
          </td>
          <td class="row-meta c"><?= e(initials_list($t['employees']) ?: '—') ?></td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  <?php endif; ?>
</div>

<div class="card">
  <h3 style="margin-bottom:12px;">Ближайшие задачи</h3>
  <?php if (!$upcomingTasks): ?>
    <div class="empty">Активных задач нет.</div>
  <?php else: ?>
    <table class="tbl">
      <thead><tr><th>Задача</th><th>Проект</th><th class="c">Срок (план)</th><th class="c">Приоритет</th><th class="c">Прогресс</th></tr></thead>
      <tbody>
      <?php foreach ($upcomingTasks as $t): ?>
        <tr>
          <td><a class="row-title" href="task_view.php?id=<?= (int) $t['id'] ?>"><?= e($t['name']) ?></a></td>
          <td><?= e($t['project_name'] ?? '—') ?></td>
          <td class="row-meta c nowrap"><?= format_date($t['deadline_plan']) ?></td>
          <td class="c"><span class="badge <?= priority_class($t['priority']) ?>"><?= priority_label($t['priority']) ?></span></td>
          <td class="c">
            <div style="display:flex; align-items:center; justify-content:center; gap:8px;">
              <div class="progress" style="width:80px;"><i style="width:<?= (int) $t['progress'] ?>%"></i></div>
              <span class="row-meta nowrap"><?= (int) $t['progress'] ?>%</span>
            </div>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  <?php endif; ?>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
