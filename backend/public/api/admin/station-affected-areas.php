<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/station_affected_areas.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
require_admin();
$method = $_SERVER['REQUEST_METHOD'] ?? '';
if ($method === 'GET') {
    $stationId = affected_area_station_id($_GET['station_id'] ?? null);
    if ($stationId === null) monitoring_error(422, 'ID pos tidak valid.', ['station_id' => 'ID pos wajib diisi.']);
    try {
        $pdo = database_connection();
        $exists = $pdo->prepare('SELECT id FROM monitoring_stations WHERE id = :id LIMIT 1');
        $exists->execute([':id' => $stationId]);
        if ($exists->fetchColumn() === false) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan.']);
        json_response(200, ['success' => true, 'areas' => affected_area_list($pdo, $stationId)]);
    } catch (Throwable $error) {
        error_log('[station.affected_areas_admin_list] ' . $error->getMessage());
        json_response(500, ['success' => false, 'message' => 'Informasi daerah terdampak sedang tidak tersedia.']);
    }
    exit;
}
if ($method !== 'POST') {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET atau POST.']);
}
$payload = monitoring_read_json();
$stationId = affected_area_station_id($payload['station_id'] ?? null);
if ($stationId === null) monitoring_error(422, 'ID pos tidak valid.', ['station_id' => 'ID pos wajib diisi.']);
[$errors, $input] = affected_area_input($payload);
if ($errors !== []) monitoring_error(422, 'Periksa isian daerah terdampak.', $errors);
try {
    $pdo = database_connection();
    $exists = $pdo->prepare('SELECT id FROM monitoring_stations WHERE id = :id LIMIT 1');
    $exists->execute([':id' => $stationId]);
    if ($exists->fetchColumn() === false) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan.']);
    $insert = $pdo->prepare('INSERT INTO station_affected_areas (station_id, area_name, condition_description, source_name) VALUES (:station_id, :area_name, :description, :source)');
    $insert->execute([':station_id' => $stationId, ':area_name' => $input['area_name'], ':description' => $input['condition_description'], ':source' => $input['source_name']]);
    $query = $pdo->prepare('SELECT id, station_id, area_name, condition_description, source_name, updated_at FROM station_affected_areas WHERE id = :id');
    $query->execute([':id' => $pdo->lastInsertId()]);
    json_response(201, ['success' => true, 'area' => affected_area_payload($pdo, $query->fetch(PDO::FETCH_ASSOC))]);
} catch (Throwable $error) {
    error_log('[station.affected_areas_admin_create] ' . $error->getMessage());
    json_response(500, ['success' => false, 'message' => 'Daerah terdampak gagal disimpan.']);
}
