<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/activity_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405,['success'=>false,'message'=>'Gunakan metode GET.']); }
try { $rows=database_connection()->query("SELECT * FROM activities WHERE status='published' ORDER BY event_date DESC,id DESC")->fetchAll(); json_response(200,['success'=>true,'activities'=>array_map('activity_item',$rows)]); }
catch(Throwable $e) { activity_log('public.list',$e); json_response(500,['success'=>false,'message'=>'Daftar kegiatan sedang tidak tersedia.']); }
