<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$tables = [
    'donation_campaigns',
    'donation_payment_config',
    'donation_confirmations',
    'donation_processing_history',
    'donation_submission_limits',
];
$placeholders = implode(',', array_fill(0, count($tables), '?'));
$statement = $pdo->prepare(
    'SELECT table_name FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name IN (' . $placeholders . ')',
);
$statement->execute($tables);
$existing = $statement->fetchAll(PDO::FETCH_COLUMN);

if (count($existing) === count($tables)) {
    echo "Migration donations sudah diterapkan. Tidak ada perubahan.\n";
    exit(0);
}
if ($existing !== []) {
    throw new RuntimeException(
        'Skema donasi parsial terdeteksi (' . implode(', ', $existing) . '). Periksa setiap tabel sebelum melanjutkan; migration tidak dijalankan.',
    );
}

$path = dirname(__DIR__, 2) . '/database/migrations/011_create_donations.sql';
$sql = file_get_contents($path);
if (!is_string($sql)) {
    throw new RuntimeException('Migration donasi tidak dapat dibaca.');
}
$pdo->exec($sql);
echo "Migrasi donations selesai. Tidak ada data lama yang dihapus.\n";
