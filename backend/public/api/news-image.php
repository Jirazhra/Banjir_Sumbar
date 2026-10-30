<?php
declare(strict_types=1);
require dirname(__DIR__) . '/_response.php';
require dirname(__DIR__, 2) . '/src/database.php';
require dirname(__DIR__, 2) . '/src/admin_auth.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); http_response_code(405); exit; }
$id = $_GET['id'] ?? '';
if (!is_string($id) || preg_match('/^news-[a-f0-9]{24}$/D', $id) !== 1) { http_response_code(404); exit; }
try {
    $stmt = database_connection()->prepare('SELECT status,uploaded_image_path,uploaded_image_mime_type FROM news_articles WHERE id=:id');
    $stmt->execute([':id' => $id]); $row = $stmt->fetch();
    if ($row === false || !is_string($row['uploaded_image_path']) || !is_string($row['uploaded_image_mime_type'])) { http_response_code(404); exit; }
    if ($row['status'] !== 'published') {
        try { require_admin(); } catch (Throwable) { http_response_code(404); exit; }
    }
    if (preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D', $row['uploaded_image_path']) !== 1) { http_response_code(404); exit; }
    $path = dirname(__DIR__, 2) . '/storage/news/' . $row['uploaded_image_path'];
    $mime = ['image/jpeg', 'image/png', 'image/webp'];
    if (!is_file($path) || !in_array($row['uploaded_image_mime_type'], $mime, true)) { http_response_code(404); exit; }
    header('Content-Type: ' . $row['uploaded_image_mime_type']); header('X-Content-Type-Options: nosniff'); header('Cache-Control: public, max-age=3600');
    header('Content-Length: ' . filesize($path)); readfile($path);
} catch (Throwable $error) { error_log('[news.image] ' . get_class($error) . ': ' . $error->getMessage()); http_response_code(500); }
