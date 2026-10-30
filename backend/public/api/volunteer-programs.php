<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/database.php';
require dirname(__DIR__, 2) . '/src/volunteer_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405, ['success'=>false,'message'=>'Gunakan GET.']); }
try { $rows=database_connection()->query("SELECT * FROM volunteer_programs WHERE status='published' ORDER BY updated_at DESC,id DESC")->fetchAll(); json_response(200,['success'=>true,'programs'=>array_map('volunteer_program_payload',$rows)]); }
catch (Throwable $e) { volunteer_log('public.list',$e); json_response(500,['success'=>false,'message'=>'Daftar program volunteer sedang tidak tersedia.']); }
