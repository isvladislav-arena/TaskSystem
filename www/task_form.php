<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Задача';

$id = (int) (get('id', '0') ?: 0);
$isEdit = $id > 0;

// Значения по умолчанию
$task = [
    'project_id'   => null,
    'name'         => '',
    'date_created' => date('Y-m-d'),
    'deadline_plan' => null,
    'deadline_fact' => null,
    'description'  => '',
    'priority'     => 'medium',
    'progress'     => 0,
];
$assigned = []; // id ответственных

$errors = [];

if ($isEdit) {
    $stmt = db()->prepare('SELECT * FROM tasks WHERE id = ?');
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    if (!$row) {
        http_response_code(404);
        $pageTitle = 'Задача не найдена';
        include __DIR__ . '/includes/header.php';
        echo '<div class="empty">Задача с таким номером не найдена.</div>';
        include __DIR__ . '/includes/footer.php';
        exit;
    }
    $task = $row;
    $stmt = db()->prepare('SELECT employee_id FROM task_employees WHERE task_id = ?');
    $stmt->execute([$id]);
    $assigned = array_map('intval', $stmt->fetchAll(PDO::FETCH_COLUMN));
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_check();

    $task['name']          = post('name', '');
    $task['date_created']  = post('date_created', '');
    $task['deadline_plan'] = post('deadline_plan', '') ?: null;
    $task['deadline_fact'] = post('deadline_fact', '') ?: null;
    $task['description']   = post('description', '');
    $task['priority']      = post('priority', 'medium');
    $task['progress']      = (int) (post('progress', '0') ?? 0);
    $projectId             = (int) (post('project_id', '0') ?? 0);
    $task['project_id']    = $projectId > 0 ? $projectId : null;
    $assignedPost          = array_map('intval', (array) ($_POST['employees'] ?? []));

    // Валидация
    if ($task['name'] === '') {
        $errors[] = 'Заполните наименование задачи.';
    }
    if ($task['date_created'] === '' || !preg_match('/^\d{4}-\d{2}-\d{2}$/', $task['date_created'])) {
        $errors[] = 'Укажите дату постановки в формате ГГГГ-ММ-ДД.';
    }
    foreach (['deadline_plan', 'deadline_fact'] as $fld) {
        if ($task[$fld] !== null && !preg_match('/^\d{4}-\d{2}-\d{2}$/', (string) $task[$fld])) {
            $errors[] = 'Даты должны быть в формате ГГГГ-ММ-ДД.';
            break;
        }
    }
    if (!in_array($task['priority'], ['low', 'medium', 'high', 'critical'], true)) {
        $errors[] = 'Неверное значение приоритета.';
    }
    if ($task['progress'] < 0 || $task['progress'] > 100) {
        $errors[] = 'Процент выполнения должен быть от 0 до 100.';
    }
    if ($task['project_id'] !== null) {
        $chk = db()->prepare('SELECT 1 FROM projects WHERE id = ?');
        $chk->execute([$task['project_id']]);
        if (!$chk->fetchColumn()) {
            $errors[] = 'Выбранный проект не существует.';
        }
    }
    foreach ($assignedPost as $eid) {
        $chk = db()->prepare('SELECT 1 FROM employees WHERE id = ?');
        $chk->execute([$eid]);
        if (!$chk->fetchColumn()) {
            $errors[] = 'Один из выбранных сотрудников не существует.';
            break;
        }
    }

    if (!$errors) {
        $pdo = db();
        try {
            $pdo->beginTransaction();
            if ($isEdit) {
                $stmt = $pdo->prepare(
                    'UPDATE tasks SET project_id=?, name=?, date_created=?, deadline_plan=?, deadline_fact=?,
                       description=?, priority=?, progress=? WHERE id = ?'
                );
                $stmt->execute([
                    $task['project_id'], $task['name'], $task['date_created'], $task['deadline_plan'],
                    $task['deadline_fact'], $task['description'], $task['priority'], $task['progress'], $id,
                ]);
            } else {
                $stmt = $pdo->prepare(
                    'INSERT INTO tasks (project_id, name, date_created, deadline_plan, deadline_fact,
                       description, priority, progress) VALUES (?,?,?,?,?,?,?,?)'
                );
                $stmt->execute([
                    $task['project_id'], $task['name'], $task['date_created'], $task['deadline_plan'],
                    $task['deadline_fact'], $task['description'], $task['priority'], $task['progress'],
                ]);
                $id = (int) $pdo->lastInsertId();
            }

            // Обновляем ответственных
            $pdo->prepare('DELETE FROM task_employees WHERE task_id = ?')->execute([$id]);
            $ins = $pdo->prepare('INSERT IGNORE INTO task_employees (task_id, employee_id) VALUES (?, ?)');
            foreach ($assignedPost as $eid) {
                $ins->execute([$id, $eid]);
            }
            $pdo->commit();

            set_flash('success', $isEdit ? 'Задача обновлена.' : 'Задача добавлена.');
            redirect('task_view.php?id=' . $id);
        } catch (Throwable $ex) {
            if ($pdo->inTransaction()) {
                $pdo->rollBack();
            }
            $errors[] = 'Ошибка базы данных: ' . $ex->getMessage();
        }
    }
}

$pageTitle = $isEdit ? 'Редактирование задачи' : 'Новая задача';

$projects = db()->query('SELECT id, name FROM projects ORDER BY name')->fetchAll();
$employees = db()->query('SELECT id, full_name, position FROM employees ORDER BY full_name')->fetchAll();

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1><?= $isEdit ? 'Редактирование задачи' : 'Новая задача' ?></h1>
    <div class="sub">Заполните карточку задания</div>
  </div>
  <a href="tasks.php" class="btn btn-ghost">К списку задач</a>
</div>

<div class="card">
  <?php if ($errors): ?>
    <div class="form-errors">
      <b>Исправьте ошибки:</b>
      <ul><?php foreach ($errors as $er): ?><li><?= e($er) ?></li><?php endforeach; ?></ul>
    </div>
  <?php endif; ?>

  <form method="post" action="task_form.php<?= $isEdit ? '?id=' . (int) $id : '' ?>">
    <?= csrf_field() ?>
    <div class="form-grid">
      <label class="fld full">
        <span class="req">Наименование</span>
        <input type="text" name="name" maxlength="255" value="<?= e($task['name']) ?>" required>
      </label>

      <label class="fld">
        <span>Проект</span>
        <select name="project_id">
          <option value="">— не выбран —</option>
          <?php foreach ($projects as $p): ?>
            <option value="<?= (int) $p['id'] ?>" <?= ((int) ($task['project_id'] ?? 0) === (int) $p['id']) ? 'selected' : '' ?>>
              <?= e($p['name']) ?>
            </option>
          <?php endforeach; ?>
        </select>
      </label>

      <label class="fld">
        <span>Приоритет</span>
        <select name="priority">
          <?php foreach (['low' => 'Низкий', 'medium' => 'Средний', 'high' => 'Высокий', 'critical' => 'Критический'] as $val => $lbl): ?>
            <option value="<?= $val ?>" <?= ($task['priority'] === $val) ? 'selected' : '' ?>><?= $lbl ?></option>
          <?php endforeach; ?>
        </select>
      </label>

      <label class="fld">
        <span class="req">Дата постановки</span>
        <input type="date" name="date_created" value="<?= e($task['date_created']) ?>" required>
      </label>

      <label class="fld">
        <span>Дата окончания (план)</span>
        <input type="date" name="deadline_plan" value="<?= e($task['deadline_plan']) ?>">
      </label>

      <label class="fld">
        <span>Дата окончания (факт)</span>
        <input type="date" name="deadline_fact" value="<?= e($task['deadline_fact']) ?>">
      </label>

      <label class="fld">
        <span>Процент выполнения (0–100)</span>
        <input type="number" name="progress" min="0" max="100" value="<?= (int) $task['progress'] ?>">
      </label>

      <label class="fld full">
        <span>Описание</span>
        <textarea name="description" placeholder="Подробное описание задачи..."><?= e($task['description']) ?></textarea>
      </label>

      <div class="fld full">
        <span>Ответственные сотрудники</span>
        <div class="emp-picker">
          <?php foreach ($employees as $em): ?>
            <label>
              <input type="checkbox" name="employees[]" value="<?= (int) $em['id'] ?>"
                <?= in_array((int) $em['id'], $assigned, true) ? 'checked' : '' ?>>
              <span><?= e($em['full_name']) ?> <span class="pos">· <?= e($em['position']) ?></span></span>
            </label>
          <?php endforeach; ?>
        </div>
      </div>
    </div>

    <div class="form-actions">
      <button type="submit" class="btn"><?= $isEdit ? 'Сохранить изменения' : 'Добавить задачу' ?></button>
      <a href="tasks.php" class="btn btn-ghost">Отмена</a>
    </div>
  </form>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
