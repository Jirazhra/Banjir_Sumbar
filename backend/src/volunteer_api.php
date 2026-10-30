<?php
declare(strict_types=1);
require_once __DIR__ . '/admin_auth.php';

function volunteer_error(int $status, string $message, array $errors = []): never {
    $body = ['success' => false, 'message' => $message]; if ($errors !== []) $body['errors'] = $errors;
    json_response($status, $body);
}
function volunteer_encryption_key(): string {
    static $key=null;
    if(is_string($key))return $key;
    $config=require dirname(__DIR__).'/config/config.local.php';
    $hex=$config['volunteer_encryption_key']??'';
    if(!is_string($hex)||preg_match('/^[a-f0-9]{64}$/D',$hex)!==1)throw new RuntimeException('Volunteer encryption key is missing or invalid.');
    $decoded=hex2bin($hex);if(!is_string($decoded)||strlen($decoded)!==32)throw new RuntimeException('Volunteer encryption key is invalid.');
    return $key=$decoded;
}
function volunteer_encrypt(string $plain): string {
    $nonce=random_bytes(12);$tag='';$cipher=openssl_encrypt($plain,'aes-256-gcm',volunteer_encryption_key(),OPENSSL_RAW_DATA,$nonce,$tag);
    if(!is_string($cipher))throw new RuntimeException('Volunteer PII encryption failed.');
    return 'enc:v1:'.base64_encode($nonce.$tag.$cipher);
}
function volunteer_decrypt(?string $value): string {
    if($value===null)return '';
    if(!str_starts_with($value,'enc:v1:'))return $value;
    $raw=base64_decode(substr($value,7),true);if(!is_string($raw)||strlen($raw)<28)throw new RuntimeException('Volunteer PII ciphertext is invalid.');
    $plain=openssl_decrypt(substr($raw,28),'aes-256-gcm',volunteer_encryption_key(),OPENSSL_RAW_DATA,substr($raw,0,12),substr($raw,12,16));
    if(!is_string($plain))throw new RuntimeException('Volunteer PII could not be decrypted.');return $plain;
}
function volunteer_encrypt_document(string $plain): string {
    $nonce=random_bytes(12);$tag='';$cipher=openssl_encrypt($plain,'aes-256-gcm',volunteer_encryption_key(),OPENSSL_RAW_DATA,$nonce,$tag);
    if(!is_string($cipher))throw new RuntimeException('Volunteer document encryption failed.');
    return 'VFD1'.$nonce.$tag.$cipher;
}
function volunteer_decrypt_document(string $encrypted): string {
    if(strlen($encrypted)<32||substr($encrypted,0,4)!=='VFD1')throw new RuntimeException('Volunteer document envelope is invalid.');
    $plain=openssl_decrypt(substr($encrypted,32),'aes-256-gcm',volunteer_encryption_key(),OPENSSL_RAW_DATA,substr($encrypted,4,12),substr($encrypted,16,16));
    if(!is_string($plain))throw new RuntimeException('Volunteer document could not be decrypted.');
    return $plain;
}
function volunteer_remove_private_document(string $name): void {
    if(preg_match('/^[a-f0-9]{48}\.enc$/D',$name)!==1)return;
    $path=dirname(__DIR__).'/storage/volunteer-private/'.$name;
    if(is_file($path))@unlink($path);
}
function volunteer_store_private_document(string $plain): string {
    $directory=dirname(__DIR__).'/storage/volunteer-private';
    if(!is_dir($directory)&&!mkdir($directory,0700,true)&&!is_dir($directory))throw new RuntimeException('Volunteer private storage unavailable.');
    $realDirectory=realpath($directory);$publicRoot=realpath(dirname(__DIR__).'/public');
    if(!is_string($realDirectory)||!is_string($publicRoot)||str_starts_with(strtolower($realDirectory),strtolower($publicRoot.DIRECTORY_SEPARATOR)))throw new RuntimeException('Volunteer private storage must remain outside the document root.');
    $name=bin2hex(random_bytes(24)).'.enc';$temporary=$realDirectory.DIRECTORY_SEPARATOR.$name.'.tmp';$target=$realDirectory.DIRECTORY_SEPARATOR.$name;
    try{
        $envelope=volunteer_encrypt_document($plain);$written=file_put_contents($temporary,$envelope,LOCK_EX);
        if($written!==strlen($envelope))throw new RuntimeException('Volunteer encrypted document write was incomplete.');
        @chmod($temporary,0600);
        if(!rename($temporary,$target))throw new RuntimeException('Volunteer encrypted document could not be finalized.');
        return $name;
    }catch(Throwable $error){if(is_file($temporary))@unlink($temporary);if(is_file($target))@unlink($target);throw $error;}
}
function volunteer_load_private_document(string $name): string {
    if(preg_match('/^[a-f0-9]{48}\.enc$/D',$name)!==1)throw new RuntimeException('Volunteer document filename is invalid.');
    $path=dirname(__DIR__).'/storage/volunteer-private/'.$name;$encrypted=@file_get_contents($path);
    if(!is_string($encrypted))throw new RuntimeException('Volunteer document is unavailable.');
    return volunteer_decrypt_document($encrypted);
}
function volunteer_multipart_request_too_large(): bool {
    $max=24*1024*1024;$raw=trim((string)ini_get('post_max_size'));
    if($raw!==''&&preg_match('/^([0-9]+)\s*([KMG]?)$/iD',$raw,$m)===1){$unit=strtoupper($m[2]);$configured=(int)$m[1]*match($unit){'G'=>1073741824,'M'=>1048576,'K'=>1024,default=>1};if($configured>0)$max=min($max,$configured);}
    return (int)($_SERVER['CONTENT_LENGTH']??0)>$max;
}
function volunteer_payload(): array {
    $type = strtolower((string)($_SERVER['CONTENT_TYPE'] ?? ''));
    if(volunteer_multipart_request_too_large())volunteer_error(413,'Ukuran total pendaftaran maksimal 24 MiB.');
    if (str_starts_with($type, 'multipart/form-data')) return $_POST;
    if (!str_starts_with($type, 'application/json')) volunteer_error(415, 'Content-Type harus application/json atau multipart/form-data.');
    $raw = (string)file_get_contents('php://input');
    if (strlen($raw) > 32768) volunteer_error(413, 'Ukuran permintaan terlalu besar.');
    $decoded = json_decode($raw, true); if (!is_array($decoded)) volunteer_error(400, 'JSON permintaan tidak valid.'); return $decoded;
}
function volunteer_validate_registration_documents(array &$errors): array {
    $fields=['ktp'=>'doc_ktp','student_card'=>'doc_student_card','guardian_permission'=>'doc_guardian_permission','health_certificate'=>'doc_health_certificate'];
    $valid=[];$total=0;
    foreach(array_diff(array_keys($_FILES),array_values($fields)) as $unknown)$errors[(string)$unknown]='Field berkas tidak dikenal.';
    foreach($fields as $type=>$field){
        $f=$_FILES[$field]??null;if(!is_array($f)||($f['error']??UPLOAD_ERR_NO_FILE)===UPLOAD_ERR_NO_FILE)continue;
        if(($f['error']??UPLOAD_ERR_OK)!==UPLOAD_ERR_OK||!is_uploaded_file((string)($f['tmp_name']??''))){$errors[$field]='Berkas gagal diunggah.';continue;}
        $size=(int)($f['size']??0);$total+=$size;
        if($size<1||$size>5*1024*1024){$errors[$field]='Ukuran berkas harus antara 1 byte dan 5 MiB.';continue;}
        $tmp=(string)$f['tmp_name'];$mime=(new finfo(FILEINFO_MIME_TYPE))->file($tmp);$content=@file_get_contents($tmp);
        if(!is_string($content)){$errors[$field]='Isi berkas tidak dapat dibaca.';continue;}
        $validContent=false;
        if($mime==='application/pdf')$validContent=preg_match('/^%PDF-[0-9]\.[0-9]/',$content)===1&&str_contains(substr($content,-2048),'%%EOF');
        elseif($mime==='image/jpeg'||$mime==='image/png'){$image=@getimagesize($tmp);$expected=$mime==='image/jpeg'?IMAGETYPE_JPEG:IMAGETYPE_PNG;$validContent=is_array($image)&&($image[2]??null)===$expected&&($image['mime']??null)===$mime;}
        if(!$validContent){$errors[$field]='Konten harus berupa PDF, JPEG, atau PNG yang valid.';continue;}
        $valid[$type]=['field'=>$field,'tmp_name'=>$tmp,'mime'=>$mime,'size'=>$size,'content'=>$content];
    }
    if($total>20*1024*1024)$errors['documents_total']='Jumlah ukuran seluruh dokumen maksimal 20 MiB.';
    return $valid;
}
function volunteer_validate_program(array $p, bool $upload): array {
    $errors=[]; $allowed=['id','title','description','location','schedule','organizer','tasks','requirements','image_url','status','registration_status'];
    foreach(array_diff(array_keys($p),$allowed) as $key) $errors[(string)$key]='Field tidak dikenal atau ditentukan server.';
    $text=static function(string $key,int $max,bool $required=true) use($p,&$errors): ?string { $v=$p[$key]??''; if(!is_string($v)){ $errors[$key]='Tipe data tidak valid.'; return null; } $v=trim($v); if($required&&$v===''){ $errors[$key]='Field wajib diisi.'; return null; } if(mb_strlen($v,'UTF-8')>$max){$errors[$key]='Maksimal '.$max.' karakter.';return null;} return $v===''?null:$v; };
    $values=['title'=>$text('title',180),'description'=>$text('description',5000),'location'=>$text('location',240),'schedule'=>$text('schedule',240),'organizer'=>$text('organizer',180,false),'tasks'=>$text('tasks',3000),'requirements'=>$text('requirements',3000)];
    $image=null; $raw=$p['image_url']??'';
    if(!is_string($raw)){ $errors['image_url']='Tipe data tidak valid.'; }
    elseif(trim($raw)!==''){ $raw=trim($raw); $u=parse_url($raw); if(strlen($raw)>2048||filter_var($raw,FILTER_VALIDATE_URL)===false||!is_array($u)||!in_array(strtolower((string)($u['scheme']??'')),['http','https'],true)||empty($u['host'])||isset($u['user'])||isset($u['pass'])) $errors['image_url']='URL gambar harus URL langsung http/https yang valid.'; else $image=$raw; }
    foreach(['status'=>['draft','published'],'registration_status'=>['open','closed']] as $key=>$allowedValues){if(!is_string($p[$key]??null)||!in_array($p[$key],$allowedValues,true))$errors[$key]='Pilihan status tidak valid.';else $values[$key]=$p[$key];}
    $values['image_url']=$image;
    return ['errors'=>$errors,'values'=>$values];
}
function volunteer_store_image(): ?array {
    $f=$_FILES['image']??null; if(!is_array($f)||($f['error']??UPLOAD_ERR_NO_FILE)===UPLOAD_ERR_NO_FILE)return null;
    if(($f['error']??UPLOAD_ERR_OK)!==UPLOAD_ERR_OK||!is_uploaded_file((string)($f['tmp_name']??''))||(int)($f['size']??0)>5*1024*1024)volunteer_error(422,'Gambar gagal diunggah.',['image'=>'Pilih gambar maksimal 5 MB.']);
    $tmp=(string)$f['tmp_name']; $mime=(new finfo(FILEINFO_MIME_TYPE))->file($tmp); $ext=['image/jpeg'=>'jpg','image/png'=>'png','image/webp'=>'webp'];
    if(!is_string($mime)||!isset($ext[$mime])||@getimagesize($tmp)===false)volunteer_error(422,'Format gambar tidak didukung.',['image'=>'Pilih gambar JPEG, PNG, atau WebP yang valid.']);
    $dir=dirname(__DIR__).'/storage/volunteer'; if(!is_dir($dir)&&!mkdir($dir,0750,true)&&!is_dir($dir))throw new RuntimeException('Volunteer storage unavailable.');
    $name=bin2hex(random_bytes(24)).'.'.$ext[$mime]; if(!move_uploaded_file($tmp,$dir.'/'.$name))throw new RuntimeException('Volunteer image store failed.');
    return ['path'=>$name,'mime'=>$mime,'size'=>(int)$f['size']];
}
function volunteer_program_payload(array $r): array {
    return ['id'=>(string)$r['id'],'title'=>(string)$r['title'],'description'=>(string)$r['description'],'location'=>(string)$r['location'],'schedule'=>(string)$r['schedule'],'organizer'=>(string)($r['organizer']??''),'tasks'=>(string)$r['tasks'],'requirements'=>(string)$r['requirements'],'image_url'=>$r['uploaded_image_path']!==null?'/api/volunteer-image.php?id='.rawurlencode((string)$r['id']):$r['image_url'],'status'=>(string)$r['status'],'registration_status'=>(string)$r['registration_status'],'created_at'=>(string)$r['created_at'],'updated_at'=>(string)$r['updated_at']];
}
function volunteer_registration_payload(array $r): array {
    return ['id'=>(string)$r['id'],'program_id'=>(string)$r['program_id'],'program_title'=>(string)$r['program_title'],'full_name'=>volunteer_decrypt((string)$r['full_name']),'place_of_birth'=>volunteer_decrypt(isset($r['place_of_birth'])?(string)$r['place_of_birth']:null),'date_of_birth'=>volunteer_decrypt(isset($r['date_of_birth'])?(string)$r['date_of_birth']:null),'whatsapp'=>volunteer_decrypt((string)$r['whatsapp']),'email'=>volunteer_decrypt((string)$r['email']),'domicile'=>volunteer_decrypt((string)$r['domicile']),'social_media'=>volunteer_decrypt(isset($r['social_media'])?(string)$r['social_media']:null),'skills'=>volunteer_decrypt($r['skills']===null?null:(string)$r['skills']),'motivation'=>volunteer_decrypt((string)$r['motivation']),'status'=>(string)$r['status'],'created_at'=>(string)$r['submitted_at']];
}
function volunteer_log(string $op, Throwable $e): void { error_log(sprintf('[volunteer.%s] %s: %s at %s:%d',$op,get_class($e),$e->getMessage(),$e->getFile(),$e->getLine())); }
