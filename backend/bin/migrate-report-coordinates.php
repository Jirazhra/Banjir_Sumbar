<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$columns = ['latitude', 'longitude'];
$columnCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = :table_name AND column_name = :column_name');
$existing = [];
foreach ($columns as $column) {
    $columnCheck->execute([':table_name' => 'reports', ':column_name' => $column]);
    if ((int) $columnCheck->fetchColumn() > 0) $existing[] = $column;
}
$constraintNames = ['chk_reports_coordinate_pair', 'chk_reports_latitude_range', 'chk_reports_longitude_range'];
$constraintCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.table_constraints WHERE constraint_schema = DATABASE() AND table_name = :table_name AND constraint_name = :constraint_name');
$constraints = [];
foreach ($constraintNames as $constraint) {
    $constraintCheck->execute([':table_name' => 'reports', ':constraint_name' => $constraint]);
    if ((int) $constraintCheck->fetchColumn() > 0) $constraints[] = $constraint;
}
if (count($existing) === count($columns) && count($constraints) === count($constraintNames)) {
    fwrite(STDOUT, "Kolom koordinat laporan sudah tersedia; tidak ada perubahan.\n");
    exit(0);
}
if ($existing !== [] || $constraints !== []) {
    fwrite(STDERR, "Migrasi dihentikan karena skema koordinat laporan sudah ada sebagian. Periksa struktur sebelum melanjutkan.\n");
    exit(1);
}
$sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/012_add_report_coordinates.sql');
if (!is_string($sql)) {
    fwrite(STDERR, "File migrasi koordinat laporan tidak dapat dibaca.\n");
    exit(1);
}
try {
    $pdo->exec($sql);
    fwrite(STDOUT, "Kolom koordinat opsional berhasil ditambahkan; data laporan lama tetap tanpa koordinat.\n");
} catch (Throwable $error) {
    fwrite(STDERR, "Migrasi koordinat gagal. Data laporan tidak diubah; periksa versi MySQL dan struktur tabel.\n");
    exit(1);
}
