<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/monitoring_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$id = $_GET['id'] ?? null;
if (!is_string($id) || preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $id) !== 1) {
    monitoring_error(422, 'ID pos tidak valid.', ['id' => 'ID pos wajib diisi.']);
}
try {
    $pdo = database_connection();
    $station = monitoring_station_row($pdo, $id);
    if ($station === null) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan.']);
    $result = monitoring_station_payload($pdo, $station);
    $since = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->modify('-24 hours')->format('Y-m-d H:i:s');
    $history = [];
    if (monitoring_is_capable((string) $station['station_type'], 'water_level')) {
        $query = $pdo->prepare("SELECT id, level_cm, measured_at, created_at, source_name, is_training FROM water_level_measurements WHERE station_id = :id AND measured_at >= :since AND COALESCE(is_training, 0) = 0 AND record_status = 'active' ORDER BY measured_at ASC, id ASC LIMIT 500");
        $query->execute([':id' => $id, ':since' => $since]);
        foreach ($query->fetchAll() as $reading) $history[] = ['id' => (int) $reading['id'], 'value_cm' => (float) $reading['level_cm'], 'measured_at' => monitoring_public_datetime((string) $reading['measured_at']), 'recorded_at' => monitoring_public_datetime((string) $reading['created_at']), 'source_name' => $reading['source_name'], 'data_classification' => $reading['is_training'] === null ? 'unclassified_legacy' : 'operational'];
    }
    $rainHistory = [];
    if (monitoring_is_capable((string) $station['station_type'], 'rainfall')) {
        $query = $pdo->prepare("SELECT id, rainfall_mm, measured_at, created_at, period_start, period_end, source_name, is_training FROM rainfall_measurements WHERE station_id = :id AND measured_at >= :since AND COALESCE(is_training, 0) = 0 AND record_status = 'active' ORDER BY measured_at ASC, id ASC LIMIT 500");
        $query->execute([':id' => $id, ':since' => $since]);
        foreach ($query->fetchAll() as $reading) $rainHistory[] = ['id' => (int) $reading['id'], 'value_mm' => (float) $reading['rainfall_mm'], 'measured_at' => monitoring_public_datetime((string) $reading['measured_at']), 'period_start' => $reading['period_start'] === null ? null : monitoring_public_datetime((string) $reading['period_start']), 'period_end' => $reading['period_end'] === null ? null : monitoring_public_datetime((string) $reading['period_end']), 'recorded_at' => monitoring_public_datetime((string) $reading['created_at']), 'source_name' => $reading['source_name'], 'data_classification' => $reading['is_training'] === null ? 'unclassified_legacy' : 'operational'];
    }
    $result['water_level_history_24h'] = $history;
    $result['rainfall_history_24h'] = $rainHistory;
    json_response(200, ['success' => true, 'station' => $result]);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Detail pos sedang tidak tersedia.']);
}
