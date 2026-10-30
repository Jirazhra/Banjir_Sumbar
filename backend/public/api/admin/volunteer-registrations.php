<?php
declare(strict_types=1);
require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/volunteer_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
$method=$_SERVER['REQUEST_METHOD']??''; if(!in_array($method,['GET','POST'],true)){header('Allow: GET, POST, OPTIONS');json_response(405,['success'=>false,'message'=>'Gunakan GET atau POST.']);}
$admin=require_volunteer_manager(); $id=$_GET['id']??null;
try{
    $pdo=database_connection();
    if($method==='POST'){
        $p=volunteer_payload();
        $allowed=['id','status','reason','confirm_final_change'];$errors=[];
        foreach(array_diff(array_keys($p),$allowed) as $key)$errors[(string)$key]='Field tidak dikenal.';
        if(!is_string($p['id']??null)||preg_match('/^vreg-[a-f0-9]{24}$/D',$p['id'])!==1)$errors['id']='ID pendaftar tidak valid.';
        $validStatuses=['received','reviewing','accepted','rejected'];
        if(!is_string($p['status']??null)||!in_array($p['status'],$validStatuses,true))$errors['status']='Status pendaftaran tidak valid.';
        $reason=is_string($p['reason']??null)?trim($p['reason']):'';
        if(mb_strlen($reason,'UTF-8')>1000)$errors['reason']='Alasan maksimal 1000 karakter.';
        if(array_key_exists('confirm_final_change',$p)&&!is_bool($p['confirm_final_change']))$errors['confirm_final_change']='Konfirmasi harus berupa boolean.';
        if($errors)volunteer_error(422,'Validasi perubahan status gagal.',$errors);
        $pdo->beginTransaction();
        $q=$pdo->prepare('SELECT status FROM volunteer_registrations WHERE id=:id FOR UPDATE');$q->execute([':id'=>$p['id']]);$old=$q->fetch();
        if(!$old){$pdo->rollBack();json_response(404,['success'=>false,'message'=>'Pendaftar tidak ditemukan.']);}
        $from=(string)$old['status'];$to=(string)$p['status'];
        if($from===$to){$pdo->rollBack();json_response(409,['success'=>false,'message'=>'Status pendaftar sudah sama.']);}
        $allowedTransition=($from==='received'&&$to==='reviewing')||($from==='reviewing'&&in_array($to,['accepted','rejected'],true))||(in_array($from,['accepted','rejected'],true)&&$to==='reviewing');
        $finalOverride=in_array($from,['accepted','rejected'],true)&&$to==='reviewing';
        if(!$allowedTransition){$pdo->rollBack();json_response(409,['success'=>false,'message'=>'Transisi status tidak diperbolehkan.']);}
        if($finalOverride){
            if(mb_strlen($reason,'UTF-8')<5||($p['confirm_final_change']??false)!==true){$pdo->rollBack();volunteer_error(422,'Perubahan hasil seleksi final memerlukan alasan dan konfirmasi eksplisit.',['reason'=>'Isi alasan minimal 5 karakter.','confirm_final_change'=>'Konfirmasi perubahan hasil seleksi final.']);}
        }elseif($reason!==''){
            if(mb_strlen($reason,'UTF-8')<5){$pdo->rollBack();volunteer_error(422,'Alasan terlalu singkat.',['reason'=>'Isi alasan minimal 5 karakter atau kosongkan.']);}
        }
        $pdo->prepare('UPDATE volunteer_registrations SET status=:status WHERE id=:id')->execute([':status'=>$to,':id'=>$p['id']]);
        $pdo->prepare('INSERT INTO volunteer_registration_status_history (registration_id,previous_status,new_status,admin_id,changed_at,reason) VALUES (:registration,:previous,:new,:admin,UTC_TIMESTAMP(),:reason)')->execute([':registration'=>$p['id'],':previous'=>$from,':new'=>$to,':admin'=>(int)$admin['id'],':reason'=>$reason===''?null:$reason]);
        $pdo->commit();json_response(200,['success'=>true,'status'=>$to]);
    }
    if(is_string($id)&&$id!==''){
        $s=$pdo->prepare('SELECT r.*,p.title program_title FROM volunteer_registrations r JOIN volunteer_programs p ON p.id=r.program_id WHERE r.id=:id');$s->execute([':id'=>$id]);$r=$s->fetch();if(!$r)json_response(404,['success'=>false,'message'=>'Pendaftar tidak ditemukan.']);
        $h=$pdo->prepare('SELECT h.previous_status,h.new_status,h.changed_at,h.reason,a.display_name admin_name FROM volunteer_registration_status_history h JOIN admins a ON a.id=h.admin_id WHERE h.registration_id=:id ORDER BY h.id DESC');$h->execute([':id'=>$id]);
        $d=$pdo->prepare('SELECT id,document_type,mime_type,size_bytes,created_at FROM volunteer_registration_documents WHERE registration_id=:id ORDER BY created_at,document_type');$d->execute([':id'=>$id]);
        json_response(200,['success'=>true,'registration'=>volunteer_registration_payload($r),'status_history'=>array_map(static fn(array $row):array=>['previous_status'=>(string)$row['previous_status'],'new_status'=>(string)$row['new_status'],'changed_at'=>(string)$row['changed_at'],'reason'=>$row['reason']===null?null:(string)$row['reason'],'admin_name'=>(string)$row['admin_name']],$h->fetchAll()),'documents'=>array_map(static fn(array $row):array=>['id'=>(string)$row['id'],'type'=>(string)$row['document_type'],'mime_type'=>(string)$row['mime_type'],'size_bytes'=>(int)$row['size_bytes'],'created_at'=>(string)$row['created_at']],$d->fetchAll())]);
    }
    $rows=$pdo->query('SELECT r.*,p.title program_title FROM volunteer_registrations r JOIN volunteer_programs p ON p.id=r.program_id ORDER BY r.submitted_at DESC,r.id DESC')->fetchAll();json_response(200,['success'=>true,'registrations'=>array_map('volunteer_registration_payload',$rows)]);
}catch(Throwable $e){if(isset($pdo)&&$pdo->inTransaction())$pdo->rollBack();volunteer_log('registration_admin',$e);json_response(500,['success'=>false,'message'=>'Permintaan pendaftar volunteer gagal diproses.']);}
