<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__,2) . '/src/activity_api.php';
$id=$_GET['id']??''; if(!is_string($id)||preg_match('/^activity-[a-f0-9]{24}$/D',$id)!==1){http_response_code(404);exit;}
try{$s=database_connection()->prepare('SELECT status,uploaded_image_path,uploaded_image_mime_type FROM activities WHERE id=:id');$s->execute([':id'=>$id]);$r=$s->fetch();if(!$r||!is_string($r['uploaded_image_path'])||!is_string($r['uploaded_image_mime_type'])){http_response_code(404);exit;}if($r['status']!=='published')require_admin();if(preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D',$r['uploaded_image_path'])!==1){http_response_code(404);exit;}$path=dirname(__DIR__,2).'/storage/activities/'.$r['uploaded_image_path'];if(!is_file($path)||!in_array($r['uploaded_image_mime_type'],['image/jpeg','image/png','image/webp'],true)){http_response_code(404);exit;}header('Content-Type: '.$r['uploaded_image_mime_type']);header('X-Content-Type-Options: nosniff');header('Cache-Control: public, max-age=3600');header('Content-Length: '.filesize($path));readfile($path);}catch(Throwable $e){activity_log('image',$e);http_response_code(500);}
