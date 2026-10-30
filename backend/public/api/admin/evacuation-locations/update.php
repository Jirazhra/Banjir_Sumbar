<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/evacuation_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
$payload = evacuation_read_json();
$id = $payload['id'] ?? null;
if (!is_string($id) || preg_match('/^evac-[a-f0-9]{24}$/D', $id) !== 1) {
    evacuation_error(422, 'ID lokasi tidak valid.', ['id' => 'ID lokasi wajib diisi.']);
}
['errors' => $errors, 'values' => $values] = evacuation_validate_location($payload);
if ($errors !== []) evacuation_error(422, 'Validasi lokasi evakuasi gagal.', $errors);

try {
    $pdo = database_connection();
    $values['id'] = $id;
    $values['updated_by_admin_id'] = (int) $admin['id'];
    $sql = 'UPDATE evacuation_locations SET name=:name,location_type=:location_type,address=:address,area=:area,subdistrict=:subdistrict,latitude=:latitude,longitude=:longitude,facilities_json=:facilities_json,capacity=:capacity,contact=:contact,operating_hours=:operating_hours,operational_status=:operational_status,source_name=:source_name,is_active=:is_active,updated_by_admin_id=:updated_by_admin_id WHERE id=:id';
    $update = $pdo->prepare($sql);
    $update->execute(array_combine(array_map(static fn(string $key): string => ':' . $key, array_keys($values)), array_values($values)));
    if ($update->rowCount() === 0) {
        $exists = $pdo->prepare('SELECT 1 FROM evacuation_locations WHERE id = :id');
        $exists->execute([':id' => $id]);
        if ($exists->fetchColumn() === false) json_response(404, ['success' => false, 'message' => 'Lokasi evakuasi tidak ditemukan.']);
    }
    json_response(200, ['success' => true, 'location' => ['id' => $id, 'is_active' => (bool) $values['is_active']]]);
} catch (Throwable $error) {
    evacuation_log_failure('admin.update', $error);
    json_response(500, ['success' => false, 'message' => 'Lokasi evakuasi gagal diperbarui.']);
}
