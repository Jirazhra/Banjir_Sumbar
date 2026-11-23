<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
try {
    $pdo = database_connection();
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/017_create_ai_river_watch_demo.sql');
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('Missing migration');
    $pdo->exec($sql);
    echo "Tabel ai_river_watch_demo_readings siap. Data lama tidak dihapus.\n";
} catch (Throwable $e) {
    fwrite(STDERR, "Migrasi gagal. Cek MySQL dan config.local.php.\n");
    exit(1);
}
