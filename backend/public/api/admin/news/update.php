<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/news_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
$payload = news_read_json();
$hasImageUpload = isset($_FILES['image']) && (($_FILES['image']['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_NO_FILE);
$id = $payload['id'] ?? null;
if (!is_string($id) || preg_match('/^news-[a-f0-9]{24}$/D', $id) !== 1) {
    news_error(422, 'ID berita tidak valid.', ['id' => 'ID berita wajib diisi.']);
}
['errors' => $errors, 'values' => $values] = news_validate($payload, $hasImageUpload, true);
if ($errors !== []) news_error(422, 'Validasi berita gagal.', $errors);

try {
    $pdo = database_connection();
    $current = $pdo->prepare('SELECT image_url,uploaded_image_path,uploaded_image_mime_type,uploaded_image_size_bytes FROM news_articles WHERE id=:id');
    $current->execute([':id' => $id]);
    $old = $current->fetch();
    if ($old === false) json_response(404, ['success' => false, 'message' => 'Berita tidak ditemukan.']);
    $upload = news_store_upload();
    $replaceExternal = !$hasImageUpload && trim((string) ($payload['image_url'] ?? '')) !== '';
    if (!$hasImageUpload && !$replaceExternal) $values['image_url'] = $old['image_url'];
    $values['uploaded_image_path'] = $upload['path'] ?? ($replaceExternal ? null : $old['uploaded_image_path']);
    $values['uploaded_image_mime_type'] = $upload['mime'] ?? ($replaceExternal ? null : $old['uploaded_image_mime_type']);
    $values['uploaded_image_size_bytes'] = $upload['size'] ?? ($replaceExternal ? null : $old['uploaded_image_size_bytes']);
    $values['id'] = $id;
    $values['updated_by_admin_id'] = (int) $admin['id'];
    $values['published_at'] = $values['status'] === 'published' ? gmdate('Y-m-d H:i:s') : null;
    $sql = 'UPDATE news_articles SET title=:title,summary=:summary,image_url=:image_url,uploaded_image_path=:uploaded_image_path,uploaded_image_mime_type=:uploaded_image_mime_type,uploaded_image_size_bytes=:uploaded_image_size_bytes,source_name=:source_name,article_url=:article_url,status=:status,published_at=:published_at,updated_by_admin_id=:updated_by_admin_id WHERE id=:id';
    $update = $pdo->prepare($sql);
    $update->execute(array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    if ($upload !== null || $replaceExternal) {
        if (is_string($old['uploaded_image_path']) && preg_match('/^[a-f0-9]{48}\.\w+$/D', $old['uploaded_image_path'])) @unlink(dirname(__DIR__, 4) . '/storage/news/' . $old['uploaded_image_path']);
    }
    if ($update->rowCount() === 0) {
        $exists = $pdo->prepare('SELECT 1 FROM news_articles WHERE id=:id');
        $exists->execute([':id' => $id]);
        if ($exists->fetchColumn() === false) json_response(404, ['success' => false, 'message' => 'Berita tidak ditemukan.']);
    }
    json_response(200, ['success' => true, 'news' => ['id' => $id, 'status' => $values['status']]]);
} catch (Throwable $error) {
    if (isset($upload['path']) && is_string($upload['path']) && preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D', $upload['path'])) @unlink(dirname(__DIR__, 4) . '/storage/news/' . $upload['path']);
    news_log_failure('admin.update', $error);
    json_response(500, ['success' => false, 'message' => 'Berita gagal diperbarui.']);
}
