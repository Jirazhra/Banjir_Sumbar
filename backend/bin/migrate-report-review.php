<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$tables = ['reports', 'admins'];
$tableCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :name');
foreach ($tables as $table) {
    $tableCheck->execute([':name' => $table]);
    if ((int) $tableCheck->fetchColumn() === 0) {
        fwrite(STDERR, "Tabel laporan/admin belum tersedia. Jalankan migrasi dasar terlebih dahulu.\n");
        exit(1);
    }
}

$columns = ['processed_by_admin_id', 'processed_at', 'rejection_reason'];
$columnCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = :table_name AND column_name = :column_name');
$existing = [];
foreach ($columns as $column) {
    $columnCheck->execute([':table_name' => 'reports', ':column_name' => $column]);
    if ((int) $columnCheck->fetchColumn() > 0) $existing[] = $column;
}
$constraintCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.referential_constraints WHERE constraint_schema = DATABASE() AND table_name = :table_name AND constraint_name = :constraint_name');
$constraintCheck->execute([':table_name' => 'reports', ':constraint_name' => 'fk_reports_processed_by_admin']);
$hasConstraint = (int) $constraintCheck->fetchColumn() > 0;

if (count($existing) === count($columns) && $hasConstraint) {
    fwrite(STDOUT, "Kolom audit laporan sudah tersedia; tidak ada perubahan.\n");
    exit(0);
}
if ($existing !== [] || $hasConstraint) {
    fwrite(STDERR, "Migrasi dihentikan karena skema audit laporan sudah ada sebagian. Periksa struktur sebelum melanjutkan.\n");
    exit(1);
}

$sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/003_add_report_review_audit.sql');
if (!is_string($sql)) {
    fwrite(STDERR, "File migrasi audit laporan tidak dapat dibaca.\n");
    exit(1);
}
try {
    $pdo->exec($sql);
    fwrite(STDOUT, "Kolom audit status laporan berhasil ditambahkan. Data laporan lama dipertahankan.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Migrasi audit laporan gagal. Periksa struktur sebelum mencoba kembali.\n");
    exit(1);
}
