<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/database.php';
require dirname(__DIR__, 2) . '/src/volunteer_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') { header('Allow: POST, OPTIONS'); json_response(405, ['success'=>false,'message'=>'Gunakan POST.']); }

$p=volunteer_payload();
$allowed=['program_id','full_name','place_of_birth','date_of_birth','whatsapp','email','domicile','social_media','skills','motivation','consent'];
$errors=[];
foreach(array_diff(array_keys($p),$allowed) as $key)$errors[(string)$key]='Field tidak dikenal.';
$get=static function(string $key,int $max,bool $required=true) use($p,&$errors):string {
    $value=$p[$key]??'';
    if(!is_string($value)){$errors[$key]='Tipe data tidak valid.';return '';}
    $value=trim($value);
    if($required&&$value==='')$errors[$key]='Field wajib diisi.';
    if(mb_strlen($value,'UTF-8')>$max)$errors[$key]='Maksimal '.$max.' karakter.';
    return $value;
};
$programId=$get('program_id',64);$name=$get('full_name',180);$place=$get('place_of_birth',120);$dob=$get('date_of_birth',10);
$phone=$get('whatsapp',32);$email=$get('email',254);$domicile=$get('domicile',240);$social=$get('social_media',500);
$skills=$get('skills',1000,false);$motivation=$get('motivation',2000);
$date=DateTimeImmutable::createFromFormat('!Y-m-d',$dob,new DateTimeZone('Asia/Jakarta'));
$dateErrors=DateTimeImmutable::getLastErrors();
if(!$date||($dateErrors!==false&&($dateErrors['warning_count']||$dateErrors['error_count']))||$date->format('Y-m-d')!==$dob)$errors['date_of_birth']='Gunakan tanggal yang valid dengan format YYYY-MM-DD.';
elseif($dob>(new DateTimeImmutable('today',new DateTimeZone('Asia/Jakarta')))->format('Y-m-d'))$errors['date_of_birth']='Tanggal lahir tidak boleh di masa depan.';
$digits=preg_replace('/\D+/','',$phone)??'';
if(strlen($digits)<9||strlen($digits)>15)$errors['whatsapp']='Masukkan nomor telepon/WhatsApp yang valid.';
if(filter_var($email,FILTER_VALIDATE_EMAIL)===false)$errors['email']='Masukkan alamat email yang valid.';
if(mb_strlen($motivation,'UTF-8')<10)$errors['motivation']='Alasan bergabung minimal 10 karakter.';
if(($p['consent']??null)!==true&&($p['consent']??null)!=='true')$errors['consent']='Persetujuan penggunaan data wajib diberikan.';
if(preg_match('/^volunteer-[a-f0-9]{24}$/D',$programId)!==1)$errors['program_id']='Program tidak valid.';
$documents=volunteer_validate_registration_documents($errors);
if($errors)volunteer_error(422,'Validasi pendaftaran gagal.',$errors);

$pdo=null;$stored=[];
try {
    $pdo=database_connection();
    $ip=(string)($_SERVER['REMOTE_ADDR']??'');
    $ipHash=hash_hmac('sha256',$ip.'|'.(string)($_SERVER['HTTP_HOST']??''),volunteer_encryption_key());
    $pdo->prepare('DELETE FROM volunteer_submission_limits WHERE attempted_at < DATE_SUB(UTC_TIMESTAMP(), INTERVAL 1 DAY)')->execute();
    $rate=$pdo->prepare('SELECT COUNT(*) FROM volunteer_submission_limits WHERE ip_hash=:hash AND attempted_at >= DATE_SUB(UTC_TIMESTAMP(), INTERVAL 15 MINUTE)');
    $rate->execute([':hash'=>$ipHash]);
    if((int)$rate->fetchColumn()>=5)json_response(429,['success'=>false,'message'=>'Terlalu banyak percobaan pendaftaran. Coba lagi beberapa saat.']);
    $pdo->prepare('INSERT INTO volunteer_submission_limits (ip_hash) VALUES (:hash)')->execute([':hash'=>$ipHash]);
    $pdo->beginTransaction();
    $q=$pdo->prepare("SELECT registration_status FROM volunteer_programs WHERE id=:id AND status='published' FOR UPDATE");$q->execute([':id'=>$programId]);$program=$q->fetch();
    if(!$program){$pdo->rollBack();json_response(404,['success'=>false,'message'=>'Program volunteer tidak tersedia.']);}
    if($program['registration_status']!=='open'){$pdo->rollBack();json_response(409,['success'=>false,'message'=>'Pendaftaran program ini sudah ditutup.']);}
    $emailNorm=mb_strtolower($email,'UTF-8');$phoneHash=hash_hmac('sha256',$digits,volunteer_encryption_key());$emailHash=hash_hmac('sha256',$emailNorm,volunteer_encryption_key());
    $dup=$pdo->prepare('SELECT 1 FROM volunteer_registrations WHERE program_id=:program AND (whatsapp_normalized=:phone OR email_normalized=:email) LIMIT 1');
    $dup->execute([':program'=>$programId,':phone'=>$phoneHash,':email'=>$emailHash]);
    if($dup->fetchColumn()!==false){$pdo->rollBack();json_response(409,['success'=>false,'message'=>'Email atau nomor ini sudah terdaftar untuk program tersebut.','errors'=>['whatsapp'=>'Pendaftaran dengan kontak ini sudah ada.','email'=>'Pendaftaran dengan kontak ini sudah ada.']]);}
    $id='vreg-'.bin2hex(random_bytes(12));
    $insert=$pdo->prepare("INSERT INTO volunteer_registrations (id,program_id,full_name,place_of_birth,date_of_birth,whatsapp,whatsapp_normalized,email,email_normalized,domicile,social_media,skills,motivation,consent_at,status) VALUES (:id,:program,:name,:place,:dob,:phone,:phone_norm,:email,:email_norm,:domicile,:social,:skills,:motivation,UTC_TIMESTAMP(),'received')");
    $insert->execute([':id'=>$id,':program'=>$programId,':name'=>volunteer_encrypt($name),':place'=>volunteer_encrypt($place),':dob'=>volunteer_encrypt($dob),':phone'=>volunteer_encrypt($phone),':phone_norm'=>$phoneHash,':email'=>volunteer_encrypt($email),':email_norm'=>$emailHash,':domicile'=>volunteer_encrypt($domicile),':social'=>volunteer_encrypt($social),':skills'=>$skills===''?null:volunteer_encrypt($skills),':motivation'=>volunteer_encrypt($motivation)]);
    $docInsert=$pdo->prepare('INSERT INTO volunteer_registration_documents (id,registration_id,document_type,encrypted_file_name,mime_type,size_bytes) VALUES (:id,:registration,:type,:file,:mime,:size)');
    foreach($documents as $type=>$doc){$file=volunteer_store_private_document($doc['content']);$stored[]=$file;$docInsert->execute([':id'=>'vdoc-'.bin2hex(random_bytes(12)),':registration'=>$id,':type'=>$type,':file'=>$file,':mime'=>$doc['mime'],':size'=>$doc['size']]);}
    $pdo->commit();
    json_response(201,['success'=>true,'message'=>'Pendaftaran diterima. Tim akan meninjau pendaftaran; ini bukan konfirmasi diterima sebagai relawan.','registration'=>['id'=>$id,'status'=>'received']]);
} catch(Throwable $error) {
    if($pdo instanceof PDO&&$pdo->inTransaction())$pdo->rollBack();
    foreach($stored as $filename)volunteer_remove_private_document($filename);
    if($error instanceof PDOException&&$error->getCode()==='23000')json_response(409,['success'=>false,'message'=>'Email atau nomor ini sudah terdaftar untuk program tersebut.']);
    volunteer_log('registration.submit',$error);json_response(500,['success'=>false,'message'=>'Pendaftaran belum dapat dikirim. Coba lagi.']);
}
