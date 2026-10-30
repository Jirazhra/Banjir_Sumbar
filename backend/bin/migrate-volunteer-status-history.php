<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
try {
    $pdo=database_connection();
    $check=$pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name=:name');
    foreach(['admins','volunteer_registrations'] as $table){$check->execute([':name'=>$table]);if((int)$check->fetchColumn()!==1)throw new RuntimeException('Required table is missing: '.$table);}
    $check->execute([':name'=>'volunteer_registration_status_history']);
    if((int)$check->fetchColumn()===1){fwrite(STDOUT,"Riwayat status Volunteer sudah tersedia; tidak ada perubahan.\n");exit(0);}
    $sql=file_get_contents(dirname(__DIR__,2).'/database/migrations/015_create_volunteer_status_history.sql');
    if(!is_string($sql)||trim($sql)==='')throw new RuntimeException('Migration unavailable.');
    $pdo->exec($sql);fwrite(STDOUT,"Tabel riwayat status Volunteer dibuat. Data pendaftaran lama tidak diubah.\n");
}catch(Throwable $e){error_log('[volunteer.status_history_migration] '.$e->getMessage());fwrite(STDERR,"Migrasi riwayat status Volunteer gagal. Periksa konfigurasi database.\n");exit(1);}
