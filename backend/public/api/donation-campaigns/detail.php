<?php
declare(strict_types=1);
require dirname(__DIR__).'/../_response.php';
require dirname(__DIR__,3).'/src/donation_api.php';
if(($_SERVER['REQUEST_METHOD']??'')==='OPTIONS'){http_response_code(204);exit;}
if(($_SERVER['REQUEST_METHOD']??'')!=='GET'){header('Allow: GET, OPTIONS');json_response(405,['success'=>false,'message'=>'Gunakan metode GET.']);}
$id=$_GET['id']??'';
if(!is_string($id)||preg_match('/^campaign-[a-f0-9]{24}$/D',$id)!==1)json_response(404,['success'=>false,'message'=>'Kampanye tidak ditemukan.']);
try{$pdo=database_connection();$q=$pdo->prepare("SELECT c.*,COALESCE((SELECT SUM(amount_rupiah) FROM donation_confirmations WHERE campaign_id=c.id AND status='verified'),0) total_verified_rupiah FROM donation_campaigns c WHERE c.id=:id AND c.status='published' AND (c.starts_at IS NULL OR c.starts_at<=UTC_TIMESTAMP()) AND (c.ends_at IS NULL OR c.ends_at>=UTC_TIMESTAMP())");$q->execute([':id'=>$id]);$r=$q->fetch();if(!$r)json_response(404,['success'=>false,'message'=>'Kampanye tidak ditemukan atau tidak sedang dibuka.']);$a=$pdo->query('SELECT bank_name,account_name,account_number,instructions FROM donation_payment_config WHERE id=1')->fetch();json_response(200,['success'=>true,'campaign'=>donation_campaign_item($r),'payment_account'=>donation_account_item($a?:null)]);}catch(Throwable $e){donation_log('public.detail',$e);json_response(500,['success'=>false,'message'=>'Detail kampanye sedang tidak tersedia.']);}
