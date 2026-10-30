<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/admin_auth.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
try {
    $statement = database_connection()->prepare('UPDATE admin_sessions SET revoked_at = UTC_TIMESTAMP() WHERE token_hash = :token_hash AND revoked_at IS NULL');
    $statement->execute([':token_hash' => $admin['token_hash']]);
    json_response(200, ['success' => true, 'message' => 'Logout berhasil.']);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Logout belum dapat diselesaikan.']);
}
