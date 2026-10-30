<?php
declare(strict_types=1);
require dirname(__DIR__) . '/../_response.php';
require dirname(__DIR__, 3) . '/src/activity_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405,['success'=>false,'message'=>'Gunakan metode GET.']); }
$id=$_GET['id']??''; if(!is_string($id)||preg_match('/^activity-[a-f0-9]{24}$/D',$id)!==1)json_response(404,['success'=>false,'message'=>'Kegiatan tidak ditemukan.']);
try{$s=database_connection()->prepare("SELECT * FROM activities WHERE id=:id AND status='published'");$s->execute([':id'=>$id]);$r=$s->fetch();if(!$r)json_response(404,['success'=>false,'message'=>'Kegiatan tidak ditemukan.']);json_response(200,['success'=>true,'activity'=>activity_item($r)]);}catch(Throwable $e){activity_log('public.detail',$e);json_response(500,['success'=>false,'message'=>'Detail kegiatan sedang tidak tersedia.']);}
