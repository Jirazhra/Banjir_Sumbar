<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/alerts_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
$payload = monitoring_read_json();
$id = $payload['id'] ?? null;
if (!alert_id_valid($id)) monitoring_error(422, 'ID peringatan tidak valid.', ['id' => 'ID peringatan wajib diisi.']);
$validated = alert_validate(array_diff_key($payload, ['id' => true]));
if ($validated['errors'] !== []) monitoring_error(422, 'Validasi peringatan gagal.', $validated['errors']);
$values = $validated['values'];
$values['is_active'] = (int) $values['is_active'];
try {
    $pdo = database_connection();
    if ($values['station_id'] !== null) {
        $station = $pdo->prepare('SELECT id FROM monitoring_stations WHERE id = :id LIMIT 1');
        $station->execute([':id' => $values['station_id']]);
        if ($station->fetchColumn() === false) monitoring_error(422, 'Pos terkait tidak ditemukan.', ['station_id' => 'Pilih pos yang tersedia.']);
    }
    $currentQuery = $pdo->prepare('SELECT status, published_at FROM alert_announcements WHERE id = :id');
    $currentQuery->execute([':id' => $id]);
    $current = $currentQuery->fetch(PDO::FETCH_ASSOC);
    if (!is_array($current)) json_response(404, ['success' => false, 'message' => 'Peringatan tidak ditemukan.']);
    $publishedAt = $values['status'] !== 'published'
        ? null
        : (($current['status'] ?? null) === 'published' && $current['published_at'] !== null
            ? $current['published_at']
            : gmdate('Y-m-d H:i:s'));
    $update = $pdo->prepare('UPDATE alert_announcements SET title=:title,message=:message,region_name=:region_name,station_id=:station_id,source_name=:source_name,status=:status,is_active=:is_active,published_at=:published_at,updated_by_admin_id=:updated_by WHERE id=:id');
    $update->execute([':published_at' => $publishedAt, ':updated_by' => (int) $admin['id'], ':id' => $id] + array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    json_response(200, ['success' => true, 'alert' => ['id' => $id, 'status' => $values['status'], 'is_active' => (bool) $values['is_active']]]);
} catch (Throwable $error) {
    alert_log_failure('admin.update', $error);
    json_response(500, ['success' => false, 'message' => 'Peringatan gagal diperbarui.']);
}
