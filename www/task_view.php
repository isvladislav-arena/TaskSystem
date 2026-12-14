<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Карточка задачи';

$id = (int) (get('id', '0') ?: 0);
if (!$id) {
    redirect('tasks.php');
}

$stmt = db()->prepare('SELECT * FROM v_tasks WHERE id = ?');
$stmt->execute([$id]);
$task = $stmt->fetch();
if (!$task) {
    http_response_code(404);
    $pageTitle = 'Задача не найдена';
    include __DIR__ . '/includes/header.php';
    echo '<div class="empty">Задача с таким номером не найдена.</div>';
    include __DIR__ . '/includes/footer.php';
    exit;
}

// Ответственные с должностями
$respStmt = db()->prepare(
    'SELECT e.full_name, e.position FROM task_employees te
       JOIN employees e ON e.id = te.employee_id
      WHERE te.task_id = ? ORDER BY e.full_name'
);
$respStmt->execute([$id]);
$resp = $respStmt->fetchAll();

$progress = (int) $task['progress'];

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1 style="font-size:22px;"><?= e($task['name']) ?></h1>
    <div class="sub">
      <?= e($task['project_name'] ?? 'Проект не указан') ?> ·
      <span class="badge <?= priority_class($task['priority']) ?>"><?= priority_label($task['priority']) ?></span>
      <?php if (is_overdue($task)): ?><span class="badge badge-overdue">просрочено</span><?php endif; ?>
    </div>
  </div>
  <div style="display:flex; gap:10px;">
    <a href="task_form.php?id=<?= (int) $task['id'] ?>" class="btn">Изменить</a>
    <form method="post" action="task_delete.php" onsubmit="return confirm('Удалить задачу безвозвратно?');">
      <?= csrf_field() ?>
      <input type="hidden" name="id" value="<?= (int) $task['id'] ?>">
      <button class="btn btn-danger" type="submit">Удалить</button>
    </form>
    <a href="tasks.php" class="btn btn-ghost">К списку</a>
  </div>
</div>

<div class="card">
  <div class="kv">
    <dt>Проект</dt><dd><?= e($task['project_name'] ?? '—') ?></dd>
    <dt>Дата постановки</dt><dd><?= format_date($task['date_created']) ?></dd>
    <dt>Дата окончания (план)</dt><dd><?= format_date($task['deadline_plan']) ?></dd>
    <dt>Дата окончания (факт)</dt><dd><?= format_date($task['deadline_fact']) ?></dd>
    <dt>Приоритет</dt><dd><span class="badge <?= priority_class($task['priority']) ?>"><?= priority_label($task['priority']) ?></span></dd>
    <dt>Процент выполнения</dt>
    <dd>
      <div style="display:flex; align-items:center; gap:10px; max-width:340px;">
        <div class="progress <?= $progress >= 100 ? 'done' : '' ?>" style="flex:1;"><i style="width:<?= $progress ?>%"></i></div>
        <b><?= $progress ?>%</b>
      </div>
    </dd>
    <dt>Ответственные</dt>
    <dd>
      <?php if (!$resp): ?>
        <span class="row-meta">не назначены</span>
      <?php else: ?>
        <?php foreach ($resp as $r): ?>
          <div><?= e(initials_name($r['full_name'])) ?> <span class="row-meta">· <?= e($r['position']) ?></span></div>
        <?php endforeach; ?>
      <?php endif; ?>
    </dd>
  </div>
</div>

<div class="card">
  <h3>Описание</h3>
  <?php if ($task['description'] === null || $task['description'] === ''): ?>
    <div class="empty">Описание не заполнено.</div>
  <?php else: ?>
    <div class="desc-box"><?= e($task['description']) ?></div>
  <?php endif; ?>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
