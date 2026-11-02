<?php
declare(strict_types=1);

require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/sitaba_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}

try {
    json_response(200, ['success' => true] + sitaba_stations());
} catch (Throwable) {
    json_response(502, ['success' => false, 'message' => 'Data SITABA belum dapat dimuat.']);
}
