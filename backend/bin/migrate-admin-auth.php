<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$tableNames = ['admins', 'admin_sessions', 'admin_login_attempts'];
$pdo = database_connection();
$check = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :table_name');
$existing = [];
foreach ($tableNames as $tableName) {
    $check->execute([':table_name' => $tableName]);
    if ((int) $check->fetchColumn() > 0) $existing[] = $tableName;
}

if (count($existing) === count($tableNames)) {
    fwrite(STDOUT, "Tabel autentikasi admin sudah tersedia; tidak ada perubahan.\n");
    exit(0);
}
$migration = dirname(__DIR__, 2) . '/database/migrations/002_create_admin_auth.sql';
$contents = file_get_contents($migration);
if (!is_string($contents)) {
    fwrite(STDERR, "File migrasi tidak dapat dibaca.\n");
    exit(1);
}
try {
    foreach (array_filter(array_map('trim', explode(';', $contents))) as $statement) {
        if (preg_match('/^CREATE TABLE\s+([a-zA-Z_][a-zA-Z0-9_]*)/i', $statement, $match) !== 1) {
            throw new RuntimeException('Unexpected statement in admin migration.');
        }
        $check->execute([':table_name' => $match[1]]);
        if ((int) $check->fetchColumn() > 0) {
            fwrite(STDOUT, "Tabel " . $match[1] . " sudah ada; dilewati tanpa perubahan.\n");
            continue;
        }
        $pdo->exec($statement);
    }
    fwrite(STDOUT, "Migrasi autentikasi admin berhasil. Tabel laporan tidak diubah.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Migrasi gagal. Periksa tabel autentikasi sebelum mencoba kembali.\n");
    exit(1);
}
