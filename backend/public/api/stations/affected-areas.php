<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/station_affected_areas.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$stationId = affected_area_station_id($_GET['station_id'] ?? null);
if ($stationId === null) monitoring_error(422, 'ID pos tidak valid.', ['station_id' => 'ID pos wajib diisi.']);
try {
    $pdo = database_connection();
    if (monitoring_station_row($pdo, $stationId) === null) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan.']);
    json_response(200, ['success' => true, 'areas' => affected_area_list($pdo, $stationId)]);
} catch (Throwable $error) {
    error_log('[station.affected_areas_public] ' . $error->getMessage());
    json_response(500, ['success' => false, 'message' => 'Informasi daerah terdampak sedang tidak tersedia.']);
}
