<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/volunteer_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
$method=$_SERVER['REQUEST_METHOD']??''; if(!in_array($method,['GET','POST'],true)){header('Allow: GET, POST, OPTIONS');json_response(405,['success'=>false,'message'=>'Gunakan GET atau POST.']);}
$admin=require_admin();
if($method==='GET'){try{$rows=database_connection()->query('SELECT * FROM volunteer_programs ORDER BY updated_at DESC,id DESC')->fetchAll();json_response(200,['success'=>true,'programs'=>array_map('volunteer_program_payload',$rows)]);}catch(Throwable $e){volunteer_log('admin.program_list',$e);json_response(500,['success'=>false,'message'=>'Daftar program admin sedang tidak tersedia.']);}}
$p=volunteer_payload(); $upload=isset($_FILES['image'])&&($_FILES['image']['error']??UPLOAD_ERR_NO_FILE)!==UPLOAD_ERR_NO_FILE;
if(isset($p['id'])||isset($p['created_at'])||isset($p['updated_at']))volunteer_error(422,'Field sistem tidak dapat ditentukan admin.',['id'=>'ID program ditentukan server.']);
['errors'=>$errors,'values'=>$v]=volunteer_validate_program($p,$upload); if($errors)volunteer_error(422,'Validasi program gagal.',$errors);
$file=null;
try{$pdo=database_connection();$file=volunteer_store_image();$id='volunteer-'.bin2hex(random_bytes(12));$sql='INSERT INTO volunteer_programs (id,title,description,location,schedule,organizer,tasks,requirements,image_url,uploaded_image_path,uploaded_image_mime_type,uploaded_image_size_bytes,status,registration_status,created_by_admin_id,updated_by_admin_id) VALUES (:id,:title,:description,:location,:schedule,:organizer,:tasks,:requirements,:image_url,:path,:mime,:size,:status,:registration_status,:admin,:admin2)';$s=$pdo->prepare($sql);$s->execute([':id'=>$id,':path'=>$file['path']??null,':mime'=>$file['mime']??null,':size'=>$file['size']??null,':admin'=>(int)$admin['id'],':admin2'=>(int)$admin['id']]+array_combine(array_map(static fn($k)=>':'.$k,array_keys($v)),array_values($v)));json_response(201,['success'=>true,'program'=>['id'=>$id]]);}catch(Throwable $e){if(isset($file['path']))@unlink(dirname(__DIR__,3).'/storage/volunteer/'.$file['path']);volunteer_log('admin.program_create',$e);json_response(500,['success'=>false,'message'=>'Program volunteer gagal disimpan.']);}
