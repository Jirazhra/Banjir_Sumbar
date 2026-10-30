<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
$pdo = database_connection();
$exists = $pdo->query("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='activities'")->fetchColumn();
if ((int) $exists === 0) {
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/010_create_activities.sql');
    if (!is_string($sql)) throw new RuntimeException('Migration activities tidak dapat dibaca.');
    $pdo->exec($sql);
}
echo "Migrasi activities selesai. Tidak ada data lama yang dihapus." . PHP_EOL;
