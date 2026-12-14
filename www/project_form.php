<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Проект';

$id = (int) (get('id', '0') ?: 0);
$isEdit = $id > 0;

$proj = ['name' => '', 'description' => ''];
$errors = [];

if ($isEdit) {
    $stmt = db()->prepare('SELECT id, name, description FROM projects WHERE id = ?');
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    if (!$row) {
        http_response_code(404);
        $pageTitle = 'Проект не найден';
        include __DIR__ . '/includes/header.php';
        echo '<div class="empty">Проект с таким номером не найден.</div>';
        include __DIR__ . '/includes/footer.php';
        exit;
    }
    $proj = $row;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_check();

    $proj['name'] = post('name', '');
    $proj['description'] = post('description', '');

    if ($proj['name'] === '') {
        $errors[] = 'Заполните название проекта.';
    }

    if (!$errors) {
        try {
            if ($isEdit) {
                db()->prepare('UPDATE projects SET name=?, description=? WHERE id=?')
                    ->execute([$proj['name'], $proj['description'], $id]);
            } else {
                db()->prepare('INSERT INTO projects (name, description) VALUES (?,?)')
                    ->execute([$proj['name'], $proj['description']]);
            }
            set_flash('success', $isEdit ? 'Проект обновлён.' : 'Проект добавлен.');
            redirect('projects.php');
        } catch (Throwable $ex) {
            $errors[] = 'Ошибка базы данных: ' . $ex->getMessage();
        }
    }
}

$pageTitle = $isEdit ? 'Редактирование проекта' : 'Новый проект';

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1><?= $isEdit ? 'Редактирование проекта' : 'Новый проект' ?></h1>
  </div>
  <a href="projects.php" class="btn btn-ghost">К списку</a>
</div>

<div class="card">
  <?php if ($errors): ?>
    <div class="form-errors">
      <b>Исправьте ошибки:</b>
      <ul><?php foreach ($errors as $er): ?><li><?= e($er) ?></li><?php endforeach; ?></ul>
    </div>
  <?php endif; ?>

  <form method="post" action="project_form.php<?= $isEdit ? '?id=' . (int) $id : '' ?>">
    <?= csrf_field() ?>
    <div class="form-grid">
      <label class="fld full">
        <span class="req">Название</span>
        <input type="text" name="name" maxlength="200" value="<?= e($proj['name']) ?>" required>
      </label>
      <label class="fld full">
        <span>Описание</span>
        <textarea name="description" placeholder="Краткое описание проекта..."><?= e($proj['description']) ?></textarea>
      </label>
    </div>

    <div class="form-actions">
      <button type="submit" class="btn"><?= $isEdit ? 'Сохранить' : 'Добавить проект' ?></button>
      <a href="projects.php" class="btn btn-ghost">Отмена</a>
    </div>
  </form>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
