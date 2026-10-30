<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $query = $pdo->prepare("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = 'alert_announcements'");
    $query->execute();
    if ((int) $query->fetchColumn() === 1) {
        fwrite(STDOUT, "Tabel peringatan sudah tersedia; data dipertahankan.\n");
        exit(0);
    }
    foreach (['monitoring_stations', 'admins'] as $table) {
        $query = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :table');
        $query->execute([':table' => $table]);
        if ((int) $query->fetchColumn() !== 1) throw new RuntimeException('Tabel dasar belum tersedia: ' . $table);
    }
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/014_create_alert_announcements.sql');
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('File migrasi tidak ditemukan.');
    $pdo->exec($sql);
    fwrite(STDOUT, "Migrasi peringatan selesai; tabel baru kosong dan data lama tidak diubah.\n");
} catch (Throwable $error) {
    error_log('[alerts.migration] ' . $error->getMessage());
    fwrite(STDERR, "Migrasi peringatan gagal. Periksa koneksi dan skema database.\n");
    exit(1);
}
