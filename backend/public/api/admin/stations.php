<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/monitoring_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
$payload = monitoring_read_json();
[$errors, $station] = monitoring_validate_station($payload);
if ($errors !== []) monitoring_error(422, 'Validasi data pos gagal.', $errors);
foreach (['id', 'is_active', 'created_at', 'updated_at', 'latest_water_level', 'latest_rainfall', 'status'] as $reserved) {
    if (array_key_exists($reserved, $payload)) monitoring_error(422, 'Payload mengandung field yang tidak dapat diubah.', [$reserved => 'Field ini ditentukan oleh server.']);
}
try {
    $pdo = database_connection();
    $id = 'station-' . bin2hex(random_bytes(12));
    $insert = $pdo->prepare('INSERT INTO monitoring_stations (id,name,area,street_name,station_type,latitude,longitude,source_name,water_level_reference,water_level_reference_source,water_level_reference_verified_at,threshold_waspada_cm,threshold_siaga_cm,threshold_bahaya_cm,threshold_source_name,measurement_stale_after_minutes) VALUES (:id,:name,:area,:street_name,:station_type,:latitude,:longitude,:source_name,:water_level_reference,:water_level_reference_source,:water_level_reference_verified_at,:threshold_waspada_cm,:threshold_siaga_cm,:threshold_bahaya_cm,:threshold_source_name,:measurement_stale_after_minutes)');
    $insert->execute([':id' => $id] + array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($station)), array_values($station)));
    json_response(201, ['success' => true, 'station' => ['id' => $id, 'station_type' => $station['station_type']]]);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Pos gagal disimpan.']);
}
