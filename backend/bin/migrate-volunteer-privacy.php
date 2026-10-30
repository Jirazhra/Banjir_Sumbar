<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
require dirname(__DIR__) . '/src/volunteer_api.php';
try {
    volunteer_encryption_key();
    $pdo=database_connection();
    $check=$pdo->prepare("SELECT character_maximum_length FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='volunteer_registrations' AND column_name='whatsapp_normalized'");
    $check->execute();$length=$check->fetchColumn();
    if($length!==false&&(int)$length<64){$sql=file_get_contents(dirname(__DIR__,2).'/database/migrations/009_encrypt_volunteer_pii.sql');if(!is_string($sql))throw new RuntimeException('Migration unavailable.');$pdo->exec($sql);}
    elseif($length===false)throw new RuntimeException('Volunteer registrations table missing.');
    $pdo->beginTransaction();
    $rows=$pdo->query('SELECT id,full_name,whatsapp,whatsapp_normalized,email,email_normalized,domicile,skills,motivation FROM volunteer_registrations FOR UPDATE')->fetchAll();
    $update=$pdo->prepare('UPDATE volunteer_registrations SET full_name=:name,whatsapp=:phone,whatsapp_normalized=:phone_hash,email=:email,email_normalized=:email_hash,domicile=:domicile,skills=:skills,motivation=:motivation WHERE id=:id');
    foreach($rows as $r){
        $name=volunteer_decrypt((string)$r['full_name']);$phone=volunteer_decrypt((string)$r['whatsapp']);$email=volunteer_decrypt((string)$r['email']);$domicile=volunteer_decrypt((string)$r['domicile']);$skills=volunteer_decrypt($r['skills']===null?null:(string)$r['skills']);$motivation=volunteer_decrypt((string)$r['motivation']);
        $update->execute([':name'=>str_starts_with((string)$r['full_name'],'enc:v1:')?$r['full_name']:volunteer_encrypt($name),':phone'=>str_starts_with((string)$r['whatsapp'],'enc:v1:')?$r['whatsapp']:volunteer_encrypt($phone),':phone_hash'=>hash_hmac('sha256',preg_replace('/\D+/','',$phone)??'',volunteer_encryption_key()),':email'=>str_starts_with((string)$r['email'],'enc:v1:')?$r['email']:volunteer_encrypt($email),':email_hash'=>hash_hmac('sha256',mb_strtolower($email,'UTF-8'),volunteer_encryption_key()),':domicile'=>str_starts_with((string)$r['domicile'],'enc:v1:')?$r['domicile']:volunteer_encrypt($domicile),':skills'=>$skills===null?null:(str_starts_with((string)$r['skills'],'enc:v1:')?$r['skills']:volunteer_encrypt($skills)),':motivation'=>str_starts_with((string)$r['motivation'],'enc:v1:')?$r['motivation']:volunteer_encrypt($motivation),':id'=>$r['id']]);
    }
    $pdo->commit();fwrite(STDOUT,"Privasi volunteer diterapkan. Data pendaftar lama dipertahankan dan dienkripsi.\n");
}catch(Throwable $e){if(isset($pdo)&&$pdo->inTransaction())$pdo->rollBack();error_log('[volunteer.privacy_migration] '.$e->getMessage());fwrite(STDERR,"Migrasi privasi volunteer gagal. Pastikan kunci enkripsi 64 digit hex telah dikonfigurasi.\n");exit(1);}
