<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
try {
    $pdo = database_connection();
    $check = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name=:name');
    $check->execute([':name'=>'admins']);
    if ((int)$check->fetchColumn() === 0) { fwrite(STDERR,"Tabel admins belum tersedia. Jalankan migrasi autentikasi admin terlebih dahulu.\n"); exit(1); }
    $check->execute([':name'=>'volunteer_programs']); $programs = (int)$check->fetchColumn();
    $check->execute([':name'=>'volunteer_registrations']); $registrations = (int)$check->fetchColumn();
    if ($programs === 1 && $registrations === 1) { fwrite(STDOUT,"Tabel volunteer sudah tersedia; tidak ada data yang dihapus.\n"); exit(0); }
    if ($programs !== 0 || $registrations !== 0) throw new RuntimeException('Partial volunteer migration detected.');
    $sql = file_get_contents(dirname(__DIR__,2).'/database/migrations/008_create_volunteer.sql');
    if (!is_string($sql) || trim($sql)==='') throw new RuntimeException('Migration unavailable.');
    $pdo->exec($sql);
    fwrite(STDOUT,"Migrasi volunteer selesai. Tidak ada data lama yang dihapus.\n");
} catch (Throwable $e) { error_log('[volunteer.migration] '.$e->getMessage()); fwrite(STDERR,"Migrasi volunteer gagal. Periksa konfigurasi database.\n"); exit(1); }
