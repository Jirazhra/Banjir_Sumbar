<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/news_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
$method = $_SERVER['REQUEST_METHOD'] ?? '';
if (!in_array($method, ['GET', 'POST'], true)) {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan GET atau POST.']);
}
$admin = require_admin();

if ($method === 'GET') {
    try {
        $rows = database_connection()->query('SELECT * FROM news_articles ORDER BY updated_at DESC, id DESC')->fetchAll();
        json_response(200, ['success' => true, 'news' => array_map('news_payload', $rows)]);
    } catch (Throwable $error) {
        news_log_failure('admin.list', $error);
        json_response(500, ['success' => false, 'message' => 'Daftar berita admin sedang tidak tersedia.']);
    }
}

$payload = news_read_json();
$hasImageUpload = isset($_FILES['image']) && (($_FILES['image']['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE);
if (array_key_exists('id', $payload) || array_key_exists('created_at', $payload) || array_key_exists('updated_at', $payload)) {
    news_error(422, 'Payload mengandung field yang ditentukan server.', ['id' => 'ID dan waktu audit ditentukan server.']);
}
['errors' => $errors, 'values' => $values] = news_validate($payload, $hasImageUpload);
if ($errors !== []) news_error(422, 'Validasi berita gagal.', $errors);

try {
    $pdo = database_connection();
    $id = 'news-' . bin2hex(random_bytes(12));
    $upload = news_store_upload();
    $sql = 'INSERT INTO news_articles (id,title,summary,image_url,uploaded_image_path,uploaded_image_mime_type,uploaded_image_size_bytes,source_name,article_url,status,published_at,created_by_admin_id,updated_by_admin_id) '
        . 'VALUES (:id,:title,:summary,:image_url,:uploaded_image_path,:uploaded_image_mime_type,:uploaded_image_size_bytes,:source_name,:article_url,:status,:published_at,:created_by_admin_id,:updated_by_admin_id)';
    $insert = $pdo->prepare($sql);
    $insert->execute([
        ':id' => $id,
        ':published_at' => $values['status'] === 'published' ? gmdate('Y-m-d H:i:s') : null,
        ':created_by_admin_id' => (int) $admin['id'],
        ':updated_by_admin_id' => (int) $admin['id'],
        ':uploaded_image_path' => $upload['path'] ?? null,
        ':uploaded_image_mime_type' => $upload['mime'] ?? null,
        ':uploaded_image_size_bytes' => $upload['size'] ?? null,
    ] + array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    json_response(201, ['success' => true, 'news' => ['id' => $id]]);
} catch (Throwable $error) {
    if (isset($upload['path']) && is_string($upload['path']) && preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D', $upload['path'])) @unlink(dirname(__DIR__, 3) . '/storage/news/' . $upload['path']);
    news_log_failure('admin.create', $error);
    json_response(500, ['success' => false, 'message' => 'Berita gagal disimpan.']);
}
