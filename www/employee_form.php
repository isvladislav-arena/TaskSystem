<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';
require_auth();

$pageTitle = 'Сотрудник';

$id = (int) (get('id', '0') ?: 0);
$isEdit = $id > 0;

$emp = [
    'full_name' => '',
    'position'  => '',
    'phone'     => '',
    'email'     => '',
    'login'     => '',
    'photo'     => '',
];
$errors = [];

if ($isEdit) {
    $stmt = db()->prepare('SELECT id, full_name, position, phone, email, login, photo FROM employees WHERE id = ?');
    $stmt->execute([$id]);
    $row = $stmt->fetch();
    if (!$row) {
        http_response_code(404);
        $pageTitle = 'Сотрудник не найден';
        include __DIR__ . '/includes/header.php';
        echo '<div class="empty">Сотрудник с таким номером не найден.</div>';
        include __DIR__ . '/includes/footer.php';
        exit;
    }
    $emp = $row;
}

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    csrf_check();

    $emp['full_name'] = post('full_name', '');
    $emp['position']  = post('position', '');
    $emp['phone']     = post('phone', '');
    $emp['email']     = post('email', '');
    $emp['login']     = post('login', '');
    $password         = (string) ($_POST['password'] ?? '');

    if ($emp['full_name'] === '') {
        $errors[] = 'Заполните Ф.И.О.';
    }
    if ($emp['login'] === '' || !preg_match('/^[a-zA-Z0-9_.-]{3,50}$/', $emp['login'])) {
        $errors[] = 'Логин: 3–50 символов (латиница, цифры, точка, дефис, подчёркивание).';
    }
    if ($emp['email'] !== '' && !filter_var($emp['email'], FILTER_VALIDATE_EMAIL)) {
        $errors[] = 'Некорректный e-mail.';
    }
    if (!$isEdit && $password === '') {
        $errors[] = 'При добавлении сотрудника укажите пароль.';
    }
    if (strlen($password) > 0 && strlen($password) < 6) {
        $errors[] = 'Пароль должен быть не короче 6 символов.';
    }
    // Уникальность логина
    $chk = db()->prepare('SELECT 1 FROM employees WHERE login = ? AND id <> ?');
    $chk->execute([$emp['login'], $id]);
    if ($chk->fetchColumn()) {
        $errors[] = 'Такой логин уже занят.';
    }

    // Загрузка фото
    $photoExt = null;
    $deletePhoto = (($_POST['delete_photo'] ?? '') === '1');
    if (isset($_FILES['photo']) && is_uploaded_file($_FILES['photo']['tmp_name'])) {
        $f = $_FILES['photo'];
        if ($f['size'] > 0) {
            if ($f['size'] > 5 * 1024 * 1024) {
                $errors[] = 'Фото слишком большое (максимум 5 МБ).';
            } else {
                $info = @getimagesize($f['tmp_name']);
                $allowed = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
                if ($info === false || !isset($allowed[$info['mime']])) {
                    $errors[] = 'Фото должно быть изображением (JPG, PNG или WEBP).';
                } else {
                    $photoExt = $allowed[$info['mime']];
                }
            }
        }
    }

    if (!$errors) {
        try {
            if ($isEdit) {
                $stmt = db()->prepare('UPDATE employees SET full_name=?, position=?, phone=?, email=?, login=? WHERE id=?');
                $stmt->execute([$emp['full_name'], $emp['position'], $emp['phone'], $emp['email'], $emp['login'], $id]);
                if ($password !== '') {
                    $h = password_hash($password, PASSWORD_DEFAULT);
                    db()->prepare('UPDATE employees SET password_hash=? WHERE id=?')->execute([$h, $id]);
                }
            } else {
                $h = password_hash($password, PASSWORD_DEFAULT);
                $stmt = db()->prepare('INSERT INTO employees (full_name, position, phone, email, login, password_hash) VALUES (?,?,?,?,?,?)');
                $stmt->execute([$emp['full_name'], $emp['position'], $emp['phone'], $emp['email'], $emp['login'], $h]);
                $id = (int) db()->lastInsertId();
            }

            // Сохраняем / удаляем фото
            $photoError = '';
            $photoDir = __DIR__ . '/photos';
            if ($photoExt !== null) {
                if (!is_dir($photoDir) && !@mkdir($photoDir, 0770, true)) {
                    $photoError = 'Не удалось создать папку photos. Проверьте права доступа.';
                } elseif (!is_writable($photoDir)) {
                    $photoError = 'Папка photos недоступна для записи. Проверьте права доступа.';
                }
            }
            $oldPhoto = (string) ($emp['photo'] ?? '');
            if ($photoError === '' && $photoExt !== null) {
                $name = 'e' . $id . '.' . $photoExt;
                $dest = $photoDir . '/' . $name;
                if (!move_uploaded_file($_FILES['photo']['tmp_name'], $dest)) {
                    $photoError = 'Не удалось сохранить фото. Проверьте права на запись в папку photos.';
                } else {
                    db()->prepare('UPDATE employees SET photo=? WHERE id=?')->execute([$name, $id]);
                    if ($oldPhoto !== '' && $oldPhoto !== $name && is_file($photoDir . '/' . $oldPhoto)) {
                        @unlink($photoDir . '/' . $oldPhoto);
                    }
                }
            } elseif ($photoError === '' && $deletePhoto && $oldPhoto !== '') {
                if (is_file($photoDir . '/' . $oldPhoto)) {
                    @unlink($photoDir . '/' . $oldPhoto);
                }
                db()->prepare('UPDATE employees SET photo=? WHERE id=?')->execute(['', $id]);
            }

            if ($photoError !== '') {
                $errors[] = $photoError;
            } else {
                set_flash('success', $isEdit ? 'Данные сотрудника обновлены.' : 'Сотрудник добавлен.');
                redirect('employees.php');
            }
        } catch (Throwable $ex) {
            $errors[] = 'Ошибка базы данных: ' . $ex->getMessage();
        }
    }
}

$pageTitle = $isEdit ? 'Редактирование сотрудника' : 'Новый сотрудник';

include __DIR__ . '/includes/header.php';
?>

<div class="page-head">
  <div>
    <h1><?= $isEdit ? 'Редактирование сотрудника' : 'Новый сотрудник' ?></h1>
    <div class="sub">Учётная запись для входа в систему</div>
  </div>
  <a href="employees.php" class="btn btn-ghost">К списку</a>
</div>

<div class="card">
  <?php if ($errors): ?>
    <div class="form-errors">
      <b>Исправьте ошибки:</b>
      <ul><?php foreach ($errors as $er): ?><li><?= e($er) ?></li><?php endforeach; ?></ul>
    </div>
  <?php endif; ?>

  <form method="post" action="employee_form.php<?= $isEdit ? '?id=' . (int) $id : '' ?>" autocomplete="off" enctype="multipart/form-data">
    <?= csrf_field() ?>
    <div class="form-grid">
      <div class="fld full fld-photo">
        <div class="photo-edit">
          <?php if (($emp['photo'] ?? '') !== ''): ?>
            <img src="<?= e((string) employee_photo_url($emp)) ?>" alt="Фото сотрудника" class="photo-preview">
          <?php endif; ?>
          <div class="photo-side">
            <span>Фото</span>
            <input type="file" name="photo" accept="image/jpeg,image/png,image/webp">
            <div class="row-meta">JPG, PNG или WEBP, до 5 МБ.</div>
            <?php if (($emp['photo'] ?? '') !== ''): ?>
              <label class="chk"><input type="checkbox" name="delete_photo" value="1"> удалить фото</label>
            <?php endif; ?>
          </div>
        </div>
      </div>
      <label class="fld full">
        <span class="req">Ф.И.О.</span>
        <input type="text" name="full_name" maxlength="200" value="<?= e($emp['full_name']) ?>" required>
      </label>
      <label class="fld">
        <span>Должность</span>
        <input type="text" name="position" maxlength="150" value="<?= e($emp['position']) ?>">
      </label>
      <label class="fld">
        <span>Телефон</span>
        <input type="tel" name="phone" maxlength="50" value="<?= e($emp['phone']) ?>" placeholder="+7 900 000-00-00">
      </label>
      <label class="fld">
        <span>E-mail</span>
        <input type="email" name="email" maxlength="150" value="<?= e($emp['email']) ?>">
      </label>
      <label class="fld">
        <span class="req">Логин</span>
        <input type="text" name="login" maxlength="50" value="<?= e($emp['login']) ?>" required autocomplete="off">
      </label>
      <label class="fld full">
        <span>Пароль <?= $isEdit ? '(оставьте пустым, чтобы не менять)' : '' ?></span>
        <input type="password" name="password" minlength="6" autocomplete="new-password">
      </label>
    </div>

    <div class="form-actions">
      <button type="submit" class="btn"><?= $isEdit ? 'Сохранить' : 'Добавить сотрудника' ?></button>
      <a href="employees.php" class="btn btn-ghost">Отмена</a>
    </div>
  </form>
</div>

<?php include __DIR__ . '/includes/footer.php'; ?>
