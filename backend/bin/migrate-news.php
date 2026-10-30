<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

try {
    $pdo = database_connection();
    $check = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :name');
    $check->execute([':name' => 'admins']);
    if ((int) $check->fetchColumn() === 0) {
        fwrite(STDERR, "Tabel admins belum tersedia. Jalankan migrasi autentikasi admin terlebih dahulu.\n");
        exit(1);
    }
    $check->execute([':name' => 'news_articles']);
    if ((int) $check->fetchColumn() > 0) {
        fwrite(STDOUT, "Tabel news_articles sudah tersedia; tidak ada perubahan atau data yang dihapus.\n");
        exit(0);
    }
    $migration = dirname(__DIR__, 2) . '/database/migrations/006_create_news.sql';
    $sql = file_get_contents($migration);
    if (!is_string($sql) || trim($sql) === '') throw new RuntimeException('Migration file is unavailable.');
    $pdo->exec($sql);
    $check->execute([':name' => 'news_articles']);
    if ((int) $check->fetchColumn() !== 1) throw new RuntimeException('Migration verification failed.');
    fwrite(STDOUT, "Migrasi berita selesai. Tabel dan data lain tidak diubah.\n");
} catch (Throwable $error) {
    error_log('[news.migration] ' . get_class($error) . ': ' . $error->getMessage());
    fwrite(STDERR, "Migrasi berita gagal. Periksa konfigurasi dan skema database secara lokal.\n");
    exit(1);
}
