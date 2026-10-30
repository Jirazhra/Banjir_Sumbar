<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/alerts_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$id = $_GET['id'] ?? null;
if (!alert_id_valid($id)) monitoring_error(422, 'ID peringatan tidak valid.', ['id' => 'ID peringatan wajib diisi.']);
try {
    $pdo = database_connection();
    $query = $pdo->prepare(alert_select_sql("WHERE a.id = :id AND a.status = 'published' AND a.is_active = 1 LIMIT 1"));
    $query->execute([':id' => $id]);
    $row = $query->fetch(PDO::FETCH_ASSOC);
    if (!is_array($row)) json_response(404, ['success' => false, 'message' => 'Peringatan tidak ditemukan.']);
    json_response(200, ['success' => true, 'alert' => alert_payload($row)]);
} catch (Throwable $error) {
    alert_log_failure('public.detail', $error);
    json_response(500, ['success' => false, 'message' => 'Detail peringatan sedang tidak tersedia.']);
}
