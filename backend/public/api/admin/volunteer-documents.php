<?php
declare(strict_types=1);
require dirname(__DIR__,2).'/_response.php';
require dirname(__DIR__,3).'/src/database.php';
require dirname(__DIR__,3).'/src/volunteer_api.php';
if(($_SERVER['REQUEST_METHOD']??'')==='OPTIONS'){header('Allow: GET, OPTIONS');http_response_code(204);exit;}
if(($_SERVER['REQUEST_METHOD']??'')!=='GET'){header('Allow: GET');json_response(405,['success'=>false,'message'=>'Gunakan GET.']);}
require_volunteer_manager();
$id=$_GET['id']??'';
if(!is_string($id)||preg_match('/^vdoc-[a-f0-9]{24}$/D',$id)!==1)json_response(422,['success'=>false,'message'=>'ID dokumen tidak valid.']);
try{
    $pdo=database_connection();$q=$pdo->prepare('SELECT document_type,mime_type,encrypted_file_name FROM volunteer_registration_documents WHERE id=:id');$q->execute([':id'=>$id]);$doc=$q->fetch();
    if(!$doc)json_response(404,['success'=>false,'message'=>'Dokumen tidak ditemukan.']);
    $bytes=volunteer_load_private_document((string)$doc['encrypted_file_name']);
    header('Content-Type: '.(string)$doc['mime_type']);header('Content-Length: '.strlen($bytes));header('Content-Disposition: inline; filename="Dokumen-Volunteer"');header('Cache-Control: no-store, private');header('X-Content-Type-Options: nosniff');
    echo $bytes;exit;
}catch(Throwable $error){volunteer_log('document.read',$error);json_response(500,['success'=>false,'message'=>'Dokumen tidak dapat dibuka.']);}
