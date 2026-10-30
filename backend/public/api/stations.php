<?php
declare(strict_types=1);

require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/monitoring_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$type = $_GET['station_type'] ?? null;
if ($type !== null && (!is_string($type) || !in_array($type, ['awlr', 'arr', 'awlr_arr', 'cctv'], true))) {
    monitoring_error(422, 'Filter tipe pos tidak valid.', ['station_type' => 'Gunakan awlr, arr, awlr_arr, atau cctv.']);
}
try {
    $pdo = database_connection();
    $sql = 'SELECT * FROM monitoring_stations WHERE is_active = 1';
    if ($type !== null) $sql .= ' AND station_type = :type';
    $sql .= ' ORDER BY area ASC, name ASC, id ASC';
    $query = $pdo->prepare($sql);
    if ($type !== null) $query->bindValue(':type', $type);
    $query->execute();
    $stations = array_map(static fn(array $row): array => monitoring_station_payload($pdo, $row), $query->fetchAll());
    json_response(200, ['success' => true, 'stations' => $stations]);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Daftar pos sedang tidak tersedia.']);
}
