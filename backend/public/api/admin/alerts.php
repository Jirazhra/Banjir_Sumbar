<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/alerts_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
$method = $_SERVER['REQUEST_METHOD'] ?? '';
if (!in_array($method, ['GET', 'POST'], true)) {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan GET atau POST.']);
}
$admin = require_admin();
try {
    $pdo = database_connection();
    if ($method === 'GET') {
        $rows = $pdo->query(alert_select_sql('ORDER BY a.updated_at DESC, a.id DESC'))->fetchAll(PDO::FETCH_ASSOC);
        json_response(200, ['success' => true, 'alerts' => array_map('alert_payload', $rows)]);
    }
    $payload = monitoring_read_json();
    $validated = alert_validate($payload);
    if ($validated['errors'] !== []) monitoring_error(422, 'Validasi peringatan gagal.', $validated['errors']);
    $values = $validated['values'];
    $values['is_active'] = (int) $values['is_active'];
    if ($values['station_id'] !== null) {
        $station = $pdo->prepare('SELECT id FROM monitoring_stations WHERE id = :id LIMIT 1');
        $station->execute([':id' => $values['station_id']]);
        if ($station->fetchColumn() === false) monitoring_error(422, 'Pos terkait tidak ditemukan.', ['station_id' => 'Pilih pos yang tersedia.']);
    }
    $id = 'alert-' . bin2hex(random_bytes(12));
    $publishedAt = $values['status'] === 'published' ? gmdate('Y-m-d H:i:s') : null;
    $insert = $pdo->prepare('INSERT INTO alert_announcements (id,title,message,region_name,station_id,source_name,status,is_active,published_at,created_by_admin_id,updated_by_admin_id) VALUES (:id,:title,:message,:region_name,:station_id,:source_name,:status,:is_active,:published_at,:created_by,:updated_by)');
    $insert->execute([':id' => $id, ':published_at' => $publishedAt, ':created_by' => (int) $admin['id'], ':updated_by' => (int) $admin['id']] + array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    json_response(201, ['success' => true, 'alert' => ['id' => $id, 'status' => $values['status'], 'is_active' => (bool) $values['is_active']]]);
} catch (Throwable $error) {
    alert_log_failure('admin.collection', $error);
    json_response(500, ['success' => false, 'message' => 'Peringatan gagal diproses.']);
}
