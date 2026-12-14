<?php
declare(strict_types=1);

require_once __DIR__ . '/functions.php';

function start_session(): void
{
    if (session_status() !== PHP_SESSION_ACTIVE) {
        session_start();
    }
}

/** Текущий вошедший сотрудник или null */
function current_employee(): ?array
{
    start_session();
    $id = $_SESSION['employee_id'] ?? null;
    if (!$id) {
        return null;
    }
    $stmt = db()->prepare('SELECT id, full_name, position, phone, email, login FROM employees WHERE id = ?');
    $stmt->execute([(int) $id]);
    $row = $stmt->fetch();
    return $row ?: null;
}

/** Требует авторизации, иначе перебрасывает на страницу входа */
function require_auth(): array
{
    $emp = current_employee();
    if (!$emp) {
        redirect('login.php');
    }
    return $emp;
}

/** Попытка входа: возвращает сотрудника или null */
function try_login(string $login, string $password): ?array
{
    $stmt = db()->prepare('SELECT * FROM employees WHERE login = ?');
    $stmt->execute([$login]);
    $emp = $stmt->fetch();
    if ($emp && password_verify($password, $emp['password_hash'])) {
        return $emp;
    }
    return null;
}

function logout_employee(): void
{
    start_session();
    unset($_SESSION['employee_id'], $_SESSION['csrf_token']);
}
