<?php
declare(strict_types=1);

require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/evacuation_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
$type = $_GET['type'] ?? null;
if ($type !== null && (!is_string($type) || !in_array($type, ['evacuation_point', 'evacuation_route', 'post'], true))) {
    evacuation_error(422, 'Filter jenis lokasi tidak valid.', ['type' => 'Gunakan evacuation_point, evacuation_route, atau post.']);
}
try {
    $locations = [];
    // Route geometry is managed as route data, not inferred from location points.
    if ($type !== 'evacuation_route') {
        $pdo = database_connection();
        $sql = 'SELECT * FROM evacuation_locations WHERE is_active = 1';
        if ($type !== null) $sql .= ' AND location_type = :type';
        $sql .= ' ORDER BY area ASC, name ASC, id ASC';
        $query = $pdo->prepare($sql);
        if ($type !== null) $query->bindValue(':type', $type);
        $query->execute();
        $locations = array_map('evacuation_public_payload', $query->fetchAll());
    }
    json_response(200, ['success' => true, 'locations' => $locations]);
} catch (Throwable $error) {
    evacuation_log_failure('public.list', $error);
    json_response(500, ['success' => false, 'message' => 'Daftar lokasi evakuasi sedang tidak tersedia.']);
}
