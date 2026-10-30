<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $query = $pdo->prepare("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = 'station_affected_areas'");
    $query->execute();
    if ((int) $query->fetchColumn() === 1) {
        fwrite(STDOUT, "Tabel daerah terdampak sudah tersedia; data dipertahankan.\n");
        exit(0);
    }
    $query = $pdo->prepare("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = 'monitoring_stations'");
    $query->execute();
    if ((int) $query->fetchColumn() !== 1) throw new RuntimeException('Tabel pos pemantauan belum tersedia.');
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/013_create_station_affected_areas.sql');
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('File migrasi tidak ditemukan.');
    $pdo->exec($sql);
    fwrite(STDOUT, "Migrasi daerah terdampak selesai; tabel baru kosong dan data lama tidak diubah.\n");
} catch (Throwable $error) {
    error_log('[station.affected_areas_migration] ' . $error->getMessage());
    fwrite(STDERR, "Migrasi daerah terdampak gagal. Periksa koneksi dan skema database.\n");
    exit(1);
}
