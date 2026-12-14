<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Проекты';

$projects = db()->query(
    'SELECT p.*,
            (SELECT COUNT(*) FROM tasks t WHERE t.project_id = p.id) AS tasks_count
       FROM projects p ORDER BY p.name'
)->fetchAll();

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1>Проекты</h1>
    <div class="sub">Всего: <?= count($projects) ?></div>
  </div>
  <a href="project_form.php" class="btn btn-accent">+ Добавить проект</a>
</div>

<div class="card">
  <?php if (!$projects): ?>
    <div class="empty">Проекты не добавлены.</div>
  <?php else: ?>
    <table class="tbl">
      <thead><tr><th>Название</th><th>Описание</th><th>Задач</th><th></th></tr></thead>
      <tbody>
      <?php foreach ($projects as $p): ?>
        <tr>
          <td class="row-title"><?= e($p['name']) ?></td>
          <td class="row-meta"><?= e($p['description'] ?? '') ?></td>
          <td><?= (int) $p['tasks_count'] ?></td>
          <td style="white-space:nowrap;">
            <a href="project_form.php?id=<?= (int) $p['id'] ?>" class="btn btn-sm btn-ghost">Изменить</a>
            <form method="post" action="project_delete.php" style="display:inline;" onsubmit="return confirm('Удалить проект? Задачи проекта останутся, но потеряют привязку к нему.');">
              <?= csrf_field() ?>
              <input type="hidden" name="id" value="<?= (int) $p['id'] ?>">
              <button class="btn btn-link" type="submit">Удалить</button>
            </form>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>
  <?php endif; ?>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
