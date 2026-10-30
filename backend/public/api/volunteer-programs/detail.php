<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/database.php';
require dirname(__DIR__, 3) . '/src/volunteer_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405,['success'=>false,'message'=>'Gunakan GET.']); }
$id=$_GET['id']??''; if(!is_string($id)||preg_match('/^volunteer-[a-f0-9]{24}$/D',$id)!==1)json_response(404,['success'=>false,'message'=>'Program volunteer tidak ditemukan.']);
try{$s=database_connection()->prepare("SELECT * FROM volunteer_programs WHERE id=:id AND status='published'");$s->execute([':id'=>$id]);$row=$s->fetch();if(!$row)json_response(404,['success'=>false,'message'=>'Program volunteer tidak ditemukan.']);json_response(200,['success'=>true,'program'=>volunteer_program_payload($row)]);}catch(Throwable $e){volunteer_log('public.detail',$e);json_response(500,['success'=>false,'message'=>'Detail program volunteer sedang tidak tersedia.']);}
