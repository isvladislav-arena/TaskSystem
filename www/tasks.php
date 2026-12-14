<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Задачи';

/* ---------- Фильтры ---------- */
$filters = [
    'project_id'  => (int) (get('project_id', '0') ?: 0) ?: null,
    'employee_id' => (int) (get('employee_id', '0') ?: 0) ?: null,
    'priority'    => get('priority', '') ?: null,
    'status'      => get('status', '') ?: null,
    'search'      => get('search', '') ?: null,
];

function build_task_where(array $f): array
{
    $where = [];
    $params = [];
    if (!empty($f['project_id'])) {
        $where[] = 'project_id = ?';
        $params[] = (int) $f['project_id'];
    }
    if (!empty($f['employee_id'])) {
        $where[] = 'EXISTS (SELECT 1 FROM task_employees te WHERE te.task_id = v.id AND te.employee_id = ?)';
        $params[] = (int) $f['employee_id'];
    }
    if (!empty($f['priority']) && in_array($f['priority'], ['low', 'medium', 'high', 'critical'], true)) {
        $where[] = 'priority = ?';
        $params[] = $f['priority'];
    }
    if (!empty($f['status'])) {
        if ($f['status'] === 'done') {
            $where[] = 'progress >= 100';
        } elseif ($f['status'] === 'active') {
            $where[] = 'progress < 100';
        } elseif ($f['status'] === 'overdue') {
            $where[] = 'deadline_plan IS NOT NULL AND deadline_plan < CURDATE() AND progress < 100';
        }
    }
    if (!empty($f['search'])) {
        $where[] = '(v.name LIKE ? OR v.description LIKE ?)';
        $like = '%' . $f['search'] . '%';
        $params[] = $like;
        $params[] = $like;
    }
    return [$where ? 'WHERE ' . implode(' AND ', $where) : '', $params];
}

$perPage = 10;
$page = max(1, (int) (get('page', '1') ?: 1));

[$whereSql, $params] = build_task_where($filters);

$countStmt = db()->prepare("SELECT COUNT(*) FROM v_tasks v $whereSql");
$countStmt->execute($params);
$total = (int) $countStmt->fetchColumn();

$pages = max(1, (int) ceil($total / $perPage));
$page = min($page, $pages);
$offset = ($page - 1) * $perPage;

$stmt = db()->prepare(
    "SELECT * FROM v_tasks v $whereSql
      ORDER BY FIELD(priority,'critical','high','medium','low'),
               deadline_plan IS NULL, deadline_plan ASC, v.id DESC
      LIMIT ? OFFSET ?"
);
$stmt->execute([...$params, $perPage, $offset]);
$tasks = $stmt->fetchAll();

/* ---------- Списки для фильтров ---------- */
$projects = db()->query('SELECT id, name FROM projects ORDER BY name')->fetchAll();
$employees = db()->query('SELECT id, full_name FROM employees ORDER BY full_name')->fetchAll();

// Сохраняет фильтры в пагинации
function page_url(int $p, array $filters): string
{
    $q = array_filter([
        'project_id'  => $filters['project_id'],
        'employee_id' => $filters['employee_id'],
        'priority'    => $filters['priority'],
        'status'      => $filters['status'],
        'search'      => $filters['search'],
        'page'        => $p,
    ]);
    return 'tasks.php?' . http_build_query($q);
}

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1>Задачи</h1>
    <div class="sub">Всего: <?= $total ?> · страница <?= $page ?> из <?= $pages ?></div>
  </div>
  <a href="task_form.php" class="btn btn-accent">+ Добавить задачу</a>
</div>

<div class="card">
  <form method="get" class="filters">
    <div>
      <label>Проект</label>
      <select name="project_id">
        <option value="">Все</option>
        <?php foreach ($projects as $p): ?>
          <option value="<?= (int) $p['id'] ?>" <?= ($filters['project_id'] == $p['id']) ? 'selected' : '' ?>><?= e($p['name']) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div>
      <label>Сотрудник</label>
      <select name="employee_id">
        <option value="">Все</option>
        <?php foreach ($employees as $em): ?>
          <option value="<?= (int) $em['id'] ?>" <?= ($filters['employee_id'] == $em['id']) ? 'selected' : '' ?>><?= e($em['full_name']) ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div>
      <label>Приоритет</label>
      <select name="priority">
        <option value="">Все</option>
        <?php foreach (['low' => 'Низкий', 'medium' => 'Средний', 'high' => 'Высокий', 'critical' => 'Критический'] as $val => $lbl): ?>
          <option value="<?= $val ?>" <?= ($filters['priority'] === $val) ? 'selected' : '' ?>><?= $lbl ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div>
      <label>Статус</label>
      <select name="status">
        <?php foreach (['' => 'Все', 'active' => 'В работе', 'done' => 'Выполненные', 'overdue' => 'Просроченные'] as $val => $lbl): ?>
          <option value="<?= $val ?>" <?= ($filters['status'] === $val) ? 'selected' : '' ?>><?= $lbl ?></option>
        <?php endforeach; ?>
      </select>
    </div>
    <div>
      <label>Поиск</label>
      <input type="text" name="search" value="<?= e($filters['search']) ?>" placeholder="название / описание">
    </div>
    <button class="btn" type="submit">Применить</button>
    <a href="tasks.php" class="btn btn-ghost">Сбросить</a>
  </form>

  <?php if (!$tasks): ?>
    <div class="empty">Задачи не найдены. <a href="task_form.php">Добавить задачу</a></div>
  <?php else: ?>
    <table class="tbl tbl-tasks">
      <colgroup>
        <col style="width:31%"><col style="width:13%"><col style="width:10%"><col style="width:10%">
        <col style="width:10%"><col style="width:9%"><col style="width:9%"><col style="width:14%"><col style="width:4%">
      </colgroup>
      <thead>
        <tr>
          <th>Наименование</th><th>Проект</th><th class="c">Постановка</th><th class="c">Срок<br>(план)</th>
          <th class="c">Срок<br>(факт)</th><th class="c">Приоритет</th><th class="c">Выполнение</th><th class="c">Ответственные</th><th></th>
        </tr>
      </thead>
      <tbody>
      <?php foreach ($tasks as $t): ?>
        <tr>
          <td><a class="row-title" href="task_view.php?id=<?= (int) $t['id'] ?>"><?= e($t['name']) ?></a></td>
          <td><?= e($t['project_name'] ?? '—') ?></td>
          <td class="row-meta c"><?= format_date($t['date_created']) ?></td>
          <td class="row-meta c">
            <?= format_date($t['deadline_plan']) ?>
            <?php if (is_overdue($t)): ?><span class="badge badge-overdue">просрочено</span><?php endif; ?>
          </td>
          <td class="row-meta c"><?= format_date($t['deadline_fact']) ?></td>
          <td class="c"><span class="badge <?= priority_class($t['priority']) ?>"><?= priority_label($t['priority']) ?></span></td>
          <td class="c">
            <div style="display:flex; align-items:center; justify-content:center; gap:6px;">
              <div class="progress <?= (int) $t['progress'] >= 100 ? 'done' : '' ?>"><i style="width:<?= (int) $t['progress'] ?>%"></i></div>
              <span class="row-meta nowrap"><?= (int) $t['progress'] ?>%</span>
            </div>
          </td>
          <td class="row-meta c"><?= e(initials_list($t['employees']) ?: '—') ?></td>
          <td style="white-space:nowrap;">
            <a href="task_form.php?id=<?= (int) $t['id'] ?>" class="btn btn-sm btn-ghost">Изменить</a>
          </td>
        </tr>
      <?php endforeach; ?>
      </tbody>
    </table>

    <?php if ($pages > 1): ?>
      <div class="pagination">
        <?php for ($i = 1; $i <= $pages; $i++): ?>
          <?php if ($i === $page): ?>
            <span class="current"><?= $i ?></span>
          <?php else: ?>
            <a href="<?= e(page_url($i, $filters)) ?>"><?= $i ?></a>
          <?php endif; ?>
        <?php endfor; ?>
      </div>
    <?php endif; ?>
  <?php endif; ?>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
