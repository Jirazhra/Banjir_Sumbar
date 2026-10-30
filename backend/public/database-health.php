<?php
declare(strict_types=1);

require __DIR__ . '/_response.php';
require dirname(__DIR__) . '/src/database.php';

try {
    database_connection();
    json_response(200, [
        'success' => true,
        'database' => 'connected',
    ]);
} catch (Throwable $error) {
    // Internal exception details are intentionally not returned to clients.
    json_response(503, [
        'success' => false,
        'database' => 'unavailable',
        'message' => 'Koneksi database tidak tersedia.',
    ]);
}
