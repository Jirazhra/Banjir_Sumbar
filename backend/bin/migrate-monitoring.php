<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $tables = ['monitoring_stations', 'water_level_measurements', 'rainfall_measurements'];
    $existing = [];
    $check = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :table');
    foreach ($tables as $table) {
        $check->execute([':table' => $table]);
        if ((int) $check->fetchColumn() > 0) $existing[] = $table;
    }
    if ($existing !== []) {
        fwrite(STDERR, 'Migrasi dihentikan karena tabel berikut sudah ada; tidak ada tabel/data yang diubah: ' . implode(', ', $existing) . PHP_EOL);
        exit(2);
    }

    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/004_create_monitoring_stations.sql');
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('Migration file is unavailable.');
    foreach (array_filter(array_map('trim', explode(';', $sql))) as $statement) $pdo->exec($statement);
    foreach ($tables as $table) {
        $check->execute([':table' => $table]);
        if ((int) $check->fetchColumn() !== 1) throw new RuntimeException('Migration verification failed.');
    }
    fwrite(STDOUT, 'Migrasi monitoring selesai. Tabel: ' . implode(', ', $tables) . PHP_EOL);
} catch (Throwable $error) {
    fwrite(STDERR, 'Migrasi gagal. Periksa konfigurasi dan struktur database secara lokal.' . PHP_EOL);
    exit(1);
}
