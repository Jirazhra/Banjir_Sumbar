<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/station_affected_areas.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
require_admin();
$payload = monitoring_read_json();
$id = $payload['id'] ?? null;
$stationId = affected_area_station_id($payload['station_id'] ?? null);
$errors = [];
if (!is_int($id) && !(is_string($id) && ctype_digit($id))) $errors['id'] = 'ID informasi wajib diisi.';
if ($stationId === null) $errors['station_id'] = 'ID pos tidak valid.';
[$inputErrors, $input] = affected_area_input($payload);
$errors += $inputErrors;
if ($errors !== []) monitoring_error(422, 'Periksa isian daerah terdampak.', $errors);
try {
    $pdo = database_connection();
    $update = $pdo->prepare('UPDATE station_affected_areas SET area_name = :area_name, condition_description = :description, source_name = :source WHERE id = :id AND station_id = :station_id');
    $update->execute([':area_name' => $input['area_name'], ':description' => $input['condition_description'], ':source' => $input['source_name'], ':id' => (int) $id, ':station_id' => $stationId]);
    $query = $pdo->prepare('SELECT id, station_id, area_name, condition_description, source_name, updated_at FROM station_affected_areas WHERE id = :id AND station_id = :station_id');
    $query->execute([':id' => (int) $id, ':station_id' => $stationId]);
    $row = $query->fetch(PDO::FETCH_ASSOC);
    if (!is_array($row)) json_response(404, ['success' => false, 'message' => 'Informasi daerah terdampak tidak ditemukan pada pos ini.']);
    json_response(200, ['success' => true, 'area' => affected_area_payload($pdo, $row)]);
} catch (Throwable $error) {
    error_log('[station.affected_areas_admin_update] ' . $error->getMessage());
    json_response(500, ['success' => false, 'message' => 'Perubahan daerah terdampak gagal disimpan.']);
}
