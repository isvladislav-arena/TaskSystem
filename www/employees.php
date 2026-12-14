<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Сотрудники';

$employees = db()->query(
    'SELECT e.*,
            (SELECT COUNT(*) FROM task_employees te WHERE te.employee_id = e.id) AS tasks_count
       FROM employees e ORDER BY e.full_name'
)->fetchAll();

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1>Сотрудники</h1>
    <div class="sub">Всего: <?= count($employees) ?></div>
  </div>
  <a href="employee_form.php" class="btn btn-accent">+ Добавить сотрудника</a>
</div>

<div class="card">
  <?php if (!$employees): ?>
    <div class="empty">Сотрудники не добавлены.</div>
  <?php else: ?>
    <table class="tbl">
      <thead>
        <tr><th>Фото</th><th>Ф.И.О.</th><th>Должность</th><th>Телефон</th><th>E-mail</th><th>Логин</th><th>Задач</th><th></th></tr>
      </thead>
      <tbody>
      <?php foreach ($employees as $em): ?>
        <tr>
          <td class="nowrap">
            <?php if (employee_photo_url($em)): ?>
              <img src="<?= e((string) employee_photo_url($em)) ?>" class="avatar" alt="">
            <?php else: ?>
              <span class="avatar avatar-initials"><?= e(avatar_initials($em['full_name'])) ?></span>
            <?php endif; ?>
          </td>
          <td class="row-title"><?= e($em['full_name']) ?></td>
          <td><?= e($em['position']) ?></td>
          <td class="nowrap"><?= e($em['phone']) ?></td>
          <td><?= e($em['email']) ?></td>
          <td><code><?= e($em['login']) ?></code></td>
          <td><?= (int) $em['tasks_count'] ?></td>
          <td style="white-space:nowrap;">
            <a href="employee_form.php?id=<?= (int) $em['id'] ?>" class="btn btn-sm btn-ghost">Изменить</a>
            <form method="post" action="employee_delete.php" style="display:inline;" onsubmit="return confirm('Удалить сотрудника? Он будет снят со всех задач.');">
              <?= csrf_field() ?>
              <input type="hidden" name="id" value="<?= (int) $em['id'] ?>">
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
