<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/admin_auth.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
require_admin();

try {
    $pdo = database_connection();
    $rows = $pdo->query(
        'SELECT id, location, description, occurred_at, flood_depth_cm, latitude, longitude, status, created_at '
        . 'FROM reports ORDER BY created_at DESC, id DESC'
    )->fetchAll();
    $utc = new DateTimeZone('UTC');
    $jakarta = new DateTimeZone('Asia/Jakarta');
    $reports = array_map(static function (array $row) use ($utc, $jakarta): array {
        $occurredAt = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['occurred_at'], $utc);
        $reportedAt = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['created_at'], $utc);
        if ($occurredAt === false || $reportedAt === false) throw new RuntimeException('Invalid report timestamp.');
        return [
            'id' => (string) $row['id'],
            'location' => (string) $row['location'],
            'description' => (string) $row['description'],
            'occurred_at' => $occurredAt->setTimezone($jakarta)->format('Y-m-d\\TH:i:sP'),
            'flood_depth_cm' => $row['flood_depth_cm'] === null ? null : (float) $row['flood_depth_cm'],
            'latitude' => $row['latitude'] === null ? null : (float) $row['latitude'],
            'longitude' => $row['longitude'] === null ? null : (float) $row['longitude'],
            'status' => (string) $row['status'],
            'reported_at' => $reportedAt->setTimezone($jakarta)->format('Y-m-d\\TH:i:sP'),
            'photo_url' => '/api/report-photo.php?id=' . rawurlencode((string) $row['id']),
        ];
    }, $rows);
    json_response(200, ['success' => true, 'reports' => $reports]);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Daftar laporan admin sedang tidak tersedia.']);
}
