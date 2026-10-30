<?php
declare(strict_types=1);

require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/alerts_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
try {
    $pdo = database_connection();
    $rows = $pdo->query(alert_select_sql("WHERE a.status = 'published' AND a.is_active = 1 ORDER BY a.published_at DESC, a.updated_at DESC, a.id DESC LIMIT 100"))->fetchAll(PDO::FETCH_ASSOC);
    json_response(200, ['success' => true, 'alerts' => array_map('alert_payload', $rows)]);
} catch (Throwable $error) {
    alert_log_failure('public.list', $error);
    json_response(500, ['success' => false, 'message' => 'Daftar peringatan sedang tidak tersedia.']);
}
