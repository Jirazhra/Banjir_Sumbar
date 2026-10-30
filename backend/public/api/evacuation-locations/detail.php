<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/evacuation_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$id = $_GET['id'] ?? null;
if (!is_string($id) || preg_match('/^evac-[a-f0-9]{24}$/D', $id) !== 1) {
    evacuation_error(422, 'ID lokasi tidak valid.', ['id' => 'ID lokasi wajib diisi.']);
}
try {
    $query = database_connection()->prepare('SELECT * FROM evacuation_locations WHERE id = :id AND is_active = 1 LIMIT 1');
    $query->execute([':id' => $id]);
    $row = $query->fetch();
    if (!is_array($row)) json_response(404, ['success' => false, 'message' => 'Lokasi evakuasi tidak ditemukan.']);
    json_response(200, ['success' => true, 'location' => evacuation_public_payload($row)]);
} catch (Throwable $error) {
    evacuation_log_failure('public.detail', $error);
    json_response(500, ['success' => false, 'message' => 'Detail lokasi evakuasi sedang tidak tersedia.']);
}
