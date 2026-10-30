<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $tableCheck = $pdo->prepare(
        'SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :name'
    );
    $tableCheck->execute([':name' => 'admins']);
    if ((int) $tableCheck->fetchColumn() === 0) {
        fwrite(STDERR, "Tabel admins belum tersedia. Jalankan migrasi autentikasi admin terlebih dahulu.\n");
        exit(1);
    }
    $tableCheck->execute([':name' => 'evacuation_locations']);
    if ((int) $tableCheck->fetchColumn() > 0) {
        fwrite(STDOUT, "Tabel evacuation_locations sudah tersedia; tidak ada perubahan atau data yang dihapus.\n");
        exit(0);
    }

    $migration = dirname(__DIR__, 2) . '/database/migrations/005_create_evacuation_locations.sql';
    $sql = file_get_contents($migration);
    if (!is_string($sql) || trim($sql) === '') {
        throw new RuntimeException('Migration file is unavailable.');
    }
    $pdo->exec($sql);
    $tableCheck->execute([':name' => 'evacuation_locations']);
    if ((int) $tableCheck->fetchColumn() !== 1) {
        throw new RuntimeException('Migration verification failed.');
    }
    fwrite(STDOUT, "Migrasi lokasi evakuasi selesai. Data tabel lain tidak diubah.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Migrasi lokasi evakuasi gagal. Periksa konfigurasi dan skema database secara lokal.\n");
    exit(1);
}
