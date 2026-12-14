<?php
declare(strict_types=1);

/*
 * Безопасная отдача фото сотрудника.
 * Имя файла строго проверяется: e<число>.(jpg|jpeg|png|webp)
 */

require_once __DIR__ . '/functions.php';

$f = get('f', '');
if ($f === '' || !preg_match('/^e\d+\.(jpg|jpeg|png|webp)$/i', $f)) {
    http_response_code(404);
    exit('Не найдено');
}

$path = __DIR__ . '/photos/' . $f;
if (!is_file($path)) {
    http_response_code(404);
    exit('Не найдено');
}

$ext = strtolower(pathinfo($f, PATHINFO_EXTENSION));
$mime = [
    'jpg'  => 'image/jpeg',
    'jpeg' => 'image/jpeg',
    'png'  => 'image/png',
    'webp' => 'image/webp',
][$ext] ?? 'application/octet-stream';

header('Content-Type: ' . $mime);
header('Content-Length: ' . (string) filesize($path));
header('Cache-Control: private, max-age=86400');
header('X-Content-Type-Options: nosniff');
readfile($path);
