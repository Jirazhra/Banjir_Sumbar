<?php
declare(strict_types=1);

require dirname(__DIR__) . '/_response.php';
require dirname(__DIR__, 2) . '/src/database.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}

$id = (string) ($_GET['id'] ?? '');
if (preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $id) !== 1) {
    json_response(404, ['success' => false, 'message' => 'Foto laporan tidak ditemukan.']);
}

try {
    $statement = database_connection()->prepare(
        'SELECT photo_path FROM reports WHERE id = :id LIMIT 1'
    );
    $statement->execute([':id' => $id]);
    $relativePath = $statement->fetchColumn();
    if (!is_string($relativePath) || preg_match('/^reports\/[a-f0-9]{32}\.(?:jpg|png|gif|webp)$/D', $relativePath) !== 1) {
        json_response(404, ['success' => false, 'message' => 'Foto laporan tidak ditemukan.']);
    }

    $storageRoot = realpath(dirname(__DIR__, 2) . '/storage/reports');
    $publicRoot = realpath(dirname(__DIR__));
    $filePath = $storageRoot === false ? false : realpath($storageRoot . DIRECTORY_SEPARATOR . substr($relativePath, strlen('reports/')));
    if ($storageRoot === false || $publicRoot === false || $filePath === false || !is_file($filePath)
        || !str_starts_with($filePath, $storageRoot . DIRECTORY_SEPARATOR)
        || str_starts_with($filePath, $publicRoot . DIRECTORY_SEPARATOR)) {
        json_response(404, ['success' => false, 'message' => 'Foto laporan tidak ditemukan.']);
    }

    $finfo = new finfo(FILEINFO_MIME_TYPE);
    $mime = $finfo->file($filePath);
    $allowed = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
    $image = @getimagesize($filePath);
    if (!is_string($mime) || !in_array($mime, $allowed, true) || !is_array($image) || ($image['mime'] ?? '') !== $mime) {
        json_response(404, ['success' => false, 'message' => 'Foto laporan tidak ditemukan.']);
    }

    header('Content-Type: ' . $mime);
    header('Content-Length: ' . (string) filesize($filePath));
    header('X-Content-Type-Options: nosniff');
    header('Cache-Control: public, max-age=3600');
    readfile($filePath);
    exit;
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Foto laporan sedang tidak tersedia.']);
}
