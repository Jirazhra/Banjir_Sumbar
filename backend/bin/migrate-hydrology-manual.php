<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $required = [
        'monitoring_stations' => ['water_level_reference', 'water_level_reference_source', 'water_level_reference_verified_at', 'threshold_source_name', 'measurement_stale_after_minutes'],
        'water_level_measurements' => ['source_name', 'is_training', 'record_status', 'supersedes_id', 'superseded_by_id', 'correction_reason'],
        'rainfall_measurements' => ['period_start', 'period_end', 'source_name', 'is_training', 'record_status', 'supersedes_id', 'superseded_by_id', 'correction_reason'],
    ];
    $find = $pdo->prepare('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = :table AND column_name = :column');
    $present = 0;
    $total = 0;
    foreach ($required as $table => $columns) {
        foreach ($columns as $column) {
            ++$total;
            $find->execute([':table' => $table, ':column' => $column]);
            $present += (int) $find->fetchColumn();
        }
    }
    if ($present === $total) {
        fwrite(STDOUT, "Migrasi hidrologi manual sudah diterapkan; tidak ada perubahan.
");
        exit(0);
    }
    if ($present !== 0) {
        throw new RuntimeException('Skema parsial: periksa information_schema sebelum melanjutkan.');
    }
    if ($pdo->getAttribute(PDO::ATTR_DRIVER_NAME) !== 'mysql') {
        throw new RuntimeException('Migration membutuhkan MySQL.');
    }
    foreach (array_keys($required) as $table) {
        $findTable = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :table');
        $findTable->execute([':table' => $table]);
        if ((int) $findTable->fetchColumn() !== 1) throw new RuntimeException('Tabel dasar tidak ditemukan: ' . $table);
    }
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/005_hydrology_manual_metadata.sql');
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('Migration file tidak ditemukan.');
    foreach (array_filter(array_map('trim', explode(';', $sql))) as $statement) $pdo->exec($statement);
    fwrite(STDOUT, "Migrasi 005_hydrology_manual_metadata.sql selesai; tabel dan data lama dipertahankan.
");
} catch (Throwable $error) {
    fwrite(STDERR, 'Migrasi hidrologi manual gagal: ' . $error->getMessage() . PHP_EOL);
    exit(1);
}

