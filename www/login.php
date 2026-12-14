<?php
declare(strict_types=1);

require_once __DIR__ . '/auth.php';

// Если уже вошли — на дашборд
if (current_employee()) {
    redirect('index.php');
}

$pageTitle = 'Вход в систему';
$error = null;

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (!csrf_valid()) {
        $error = 'Сессия устарела. Обновите страницу (F5) и попробуйте войти снова.';
    } else {
        $login = post('login', '');
        $password = $_POST['password'] ?? '';
        if ($login === '' || $password === '') {
            $error = 'Введите логин и пароль.';
        } else {
            $emp = try_login($login, $password);
            if ($emp) {
                start_session();
                session_regenerate_id(true);
                $_SESSION['employee_id'] = (int) $emp['id'];
                redirect('index.php');
            }
            $error = 'Неверный логин или пароль.';
        }
    }
}

$csrf = csrf_token();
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
  <div class="login-wrap">
    <div class="login-logo">
      <img src="assets/logo.svg" alt="Телрос">
    </div>
    <div class="card">
      <h1 style="text-align:center; font-size:20px; margin:0 0 16px;">Вход в систему</h1>
      <?php if ($error): ?>
        <div class="alert alert-error"><?= e($error) ?></div>
      <?php endif; ?>
      <form method="post" action="login.php" autocomplete="on">
        <input type="hidden" name="csrf_token" value="<?= e($csrf) ?>">
        <label class="fld" style="margin-bottom:12px;">
          <span>Логин</span>
          <input type="text" name="login" required autofocus value="<?= e($_POST['login'] ?? '') ?>">
        </label>
        <label class="fld" style="margin-bottom:16px;">
          <span>Пароль</span>
          <input type="password" name="password" required>
        </label>
        <button class="btn" type="submit" style="width:100%; justify-content:center;">Войти</button>
      </form>
    </div>
    <p class="row-meta" style="text-align:center; margin-top:14px;">
      Демо-доступ: <b>petrov</b> / <b>petrov123</b>
    </p>
  </div>
</main>
</body>
</html>
