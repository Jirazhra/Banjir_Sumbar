<?php
declare(strict_types=1);
require __DIR__.'/../_response.php';
require dirname(__DIR__,2).'/src/donation_api.php';
if(($_SERVER['REQUEST_METHOD']??'')==='OPTIONS'){http_response_code(204);exit;}
if(($_SERVER['REQUEST_METHOD']??'')!=='GET'){header('Allow: GET, OPTIONS');json_response(405,['success'=>false,'message'=>'Gunakan metode GET.']);}
try{$sql="SELECT c.*,COALESCE(SUM(CASE WHEN d.status='verified' THEN d.amount_rupiah ELSE 0 END),0) total_verified_rupiah FROM donation_campaigns c LEFT JOIN donation_confirmations d ON d.campaign_id=c.id WHERE c.status='published' AND (c.starts_at IS NULL OR c.starts_at<=UTC_TIMESTAMP()) AND (c.ends_at IS NULL OR c.ends_at>=UTC_TIMESTAMP()) GROUP BY c.id ORDER BY c.published_at DESC,c.id DESC";$rows=database_connection()->query($sql)->fetchAll();json_response(200,['success'=>true,'campaigns'=>array_map('donation_campaign_item',$rows)]);}catch(Throwable $e){donation_log('public.list',$e);json_response(500,['success'=>false,'message'=>'Daftar kampanye donasi sedang tidak tersedia.']);}
