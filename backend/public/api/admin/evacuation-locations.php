<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/evacuation_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
$method = $_SERVER['REQUEST_METHOD'] ?? '';
if (!in_array($method, ['GET', 'POST'], true)) {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan GET atau POST.']);
}
$admin = require_admin();

if ($method === 'GET') {
    try {
        $rows = database_connection()->query('SELECT * FROM evacuation_locations ORDER BY is_active DESC, area ASC, name ASC, id ASC')->fetchAll();
        json_response(200, ['success' => true, 'locations' => array_map('evacuation_public_payload', $rows)]);
    } catch (Throwable $error) {
        evacuation_log_failure('admin.list', $error);
        json_response(500, ['success' => false, 'message' => 'Daftar lokasi evakuasi admin tidak tersedia.']);
    }
}

$payload = evacuation_read_json();
if (array_key_exists('id', $payload) || array_key_exists('created_at', $payload) || array_key_exists('updated_at', $payload)) {
    evacuation_error(422, 'Payload mengandung field yang ditentukan server.', ['id' => 'ID dan waktu dibuat ditentukan server.']);
}
['errors' => $errors, 'values' => $values] = evacuation_validate_location($payload);
if ($errors !== []) evacuation_error(422, 'Validasi lokasi evakuasi gagal.', $errors);

try {
    $pdo = database_connection();
    $id = 'evac-' . bin2hex(random_bytes(12));
    $sql = 'INSERT INTO evacuation_locations (id,name,location_type,address,area,subdistrict,latitude,longitude,facilities_json,capacity,contact,operating_hours,operational_status,source_name,is_active,created_by_admin_id,updated_by_admin_id) '
        . 'VALUES (:id,:name,:location_type,:address,:area,:subdistrict,:latitude,:longitude,:facilities_json,:capacity,:contact,:operating_hours,:operational_status,:source_name,:is_active,:created_by_admin_id,:updated_by_admin_id)';
    $insert = $pdo->prepare($sql);
    $insert->execute([':id' => $id, ':created_by_admin_id' => (int) $admin['id'], ':updated_by_admin_id' => (int) $admin['id']] + array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    json_response(201, ['success' => true, 'location' => ['id' => $id]]);
} catch (Throwable $error) {
    evacuation_log_failure('admin.create', $error);
    json_response(500, ['success' => false, 'message' => 'Lokasi evakuasi gagal disimpan.']);
}
