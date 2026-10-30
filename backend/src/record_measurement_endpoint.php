<?php
declare(strict_types=1);

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
$payload = monitoring_read_json();
$errors = [];
$id = $payload['station_id'] ?? null;
$valueKey = $isRainfall ? 'value_mm' : 'value_cm';
$value = monitoring_decimal($payload[$valueKey] ?? null, 2);
$time = monitoring_datetime_utc($payload['measured_at'] ?? null);
$source = monitoring_text($payload, 'source_name', 255);
$isTraining = $payload['is_training'] ?? null;
$correctionId = $payload['correction_of_id'] ?? null;
$reason = monitoring_text($payload, 'correction_reason', 500, $correctionId !== null);
$periodStart = $isRainfall ? monitoring_datetime_utc($payload['period_start'] ?? null) : null;
$periodEnd = $isRainfall ? monitoring_datetime_utc($payload['period_end'] ?? null) : null;
if (!is_string($id) || preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $id) !== 1) $errors['station_id'] = 'ID pos tidak valid.';
if ($value === null || (float) $value < 0) $errors[$valueKey] = 'Nilai harus angka nol atau lebih (maksimal dua desimal).';
if ($time === null) $errors['measured_at'] = 'Waktu pengamatan harus ISO 8601 ber-offset atau waktu lokal WIB.';
elseif ($time > new DateTimeImmutable('now', new DateTimeZone('UTC'))) $errors['measured_at'] = 'Waktu pengamatan tidak boleh di masa depan.';
if ($source === null) $errors['source_name'] = 'Sumber/catatan sumber wajib diisi; data lama tidak dianggap resmi.';
if (!is_bool($isTraining)) $errors['is_training'] = 'Tentukan apakah catatan ini data latihan.';
if ($correctionId !== null && (!is_int($correctionId) || $correctionId < 1)) $errors['correction_of_id'] = 'ID catatan koreksi tidak valid.';
if ($correctionId !== null && $reason === null) $errors['correction_reason'] = 'Alasan koreksi wajib diisi.';
if ($isRainfall) {
    if ($periodStart === null) $errors['period_start'] = 'Awal periode akumulasi wajib diisi.';
    if ($periodEnd === null) $errors['period_end'] = 'Akhir periode akumulasi wajib diisi.';
    if ($periodStart !== null && $periodEnd !== null && $periodEnd <= $periodStart) $errors['period_end'] = 'Akhir periode harus setelah awal periode.';
    if ($periodEnd !== null && $periodEnd > new DateTimeImmutable('now', new DateTimeZone('UTC'))) $errors['period_end'] = 'Akhir periode tidak boleh di masa depan.';
}
if (array_key_exists('recorded_by_admin_id', $payload) || array_key_exists('id', $payload) || array_key_exists('created_at', $payload)) $errors['audit'] = 'ID, admin pencatat, dan waktu pencatatan ditentukan server.';
if ($errors !== []) monitoring_error(422, 'Validasi pengukuran gagal.', $errors);
try {
    $pdo = database_connection();
    $station = monitoring_station_row($pdo, $id);
    if ($station === null) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan atau tidak aktif.']);
    $kind = $isRainfall ? 'rainfall' : 'water_level';
    if (!monitoring_is_capable((string) $station['station_type'], $kind)) monitoring_error(422, 'Tipe pos tidak menerima pengukuran ini.', ['station_id' => 'Jenis pos tidak mendukung parameter ini.']);
    $pdo->beginTransaction();
    $table = $isRainfall ? 'rainfall_measurements' : 'water_level_measurements';
    if ($isRainfall) {
        $duplicate = $pdo->prepare("SELECT id FROM rainfall_measurements WHERE station_id=:station_id AND period_start=:period_start AND period_end=:period_end AND record_status='active' LIMIT 1 FOR UPDATE");
        $duplicate->execute([':station_id'=>$id, ':period_start'=>$periodStart->format('Y-m-d H:i:s'), ':period_end'=>$periodEnd->format('Y-m-d H:i:s')]);
    } else {
        $duplicate = $pdo->prepare("SELECT id FROM water_level_measurements WHERE station_id=:station_id AND measured_at=:measured_at AND record_status='active' LIMIT 1 FOR UPDATE");
        $duplicate->execute([':station_id'=>$id, ':measured_at'=>$time->format('Y-m-d H:i:s')]);
    }
    $duplicateId = $duplicate->fetchColumn();
    if ($correctionId === null && $duplicateId !== false) {
        $pdo->rollBack();
        json_response(409, ['success'=>false, 'message'=>'Pengukuran dengan waktu/periode ini sudah ada. Gunakan koreksi dengan alasan jika nilai harus diperbaiki.', 'duplicate_id'=>(int)$duplicateId]);
    }
    $supersedesId = null;
    if ($correctionId !== null) {
        $priorFields = $isRainfall ? 'id, period_start, period_end, is_training' : 'id, measured_at, is_training';
        $prior = $pdo->prepare("SELECT $priorFields FROM $table WHERE id=:id AND station_id=:station_id AND record_status='active' FOR UPDATE");
        $prior->execute([':id'=>$correctionId, ':station_id'=>$id]);
        $priorRow = $prior->fetch(PDO::FETCH_ASSOC);
        if (!is_array($priorRow)) {
            $pdo->rollBack();
            json_response(409, ['success'=>false, 'message'=>'Catatan yang dikoreksi sudah diproses atau tidak ditemukan. Muat ulang data.']);
        }
        $sameWindow = $isRainfall
            ? $priorRow['period_start'] === $periodStart->format('Y-m-d H:i:s') && $priorRow['period_end'] === $periodEnd->format('Y-m-d H:i:s')
            : $priorRow['measured_at'] === $time->format('Y-m-d H:i:s');
        if (!$sameWindow || (int)$priorRow['is_training'] !== ($isTraining ? 1 : 0)) {
            $pdo->rollBack();
            monitoring_error(422, 'Koreksi hanya boleh memperbaiki nilai/sumber pada waktu yang sama dan mempertahankan klasifikasi data.', ['correction_of_id'=>'Waktu/periode dan klasifikasi harus sama dengan catatan asal.']);
        }
        $supersedesId = $correctionId;
    }
    if ($isRainfall) {
        $insert = $pdo->prepare("INSERT INTO rainfall_measurements (station_id,rainfall_mm,measured_at,period_start,period_end,source_name,is_training,record_status,supersedes_id,correction_reason,recorded_by_admin_id) VALUES (:station_id,:value,:measured_at,:period_start,:period_end,:source,:training,'active',:supersedes,:reason,:admin)");
        $insert->execute([':station_id'=>$id, ':value'=>$value, ':measured_at'=>$time->format('Y-m-d H:i:s'), ':period_start'=>$periodStart->format('Y-m-d H:i:s'), ':period_end'=>$periodEnd->format('Y-m-d H:i:s'), ':source'=>$source, ':training'=>$isTraining ? 1 : 0, ':supersedes'=>$supersedesId, ':reason'=>$reason, ':admin'=>(int)$admin['id']]);
    } else {
        $insert = $pdo->prepare("INSERT INTO water_level_measurements (station_id,level_cm,measured_at,source_name,is_training,record_status,supersedes_id,correction_reason,recorded_by_admin_id) VALUES (:station_id,:value,:measured_at,:source,:training,'active',:supersedes,:reason,:admin)");
        $insert->execute([':station_id'=>$id, ':value'=>$value, ':measured_at'=>$time->format('Y-m-d H:i:s'), ':source'=>$source, ':training'=>$isTraining ? 1 : 0, ':supersedes'=>$supersedesId, ':reason'=>$reason, ':admin'=>(int)$admin['id']]);
    }
    $newId = (int)$pdo->lastInsertId();
    if ($supersedesId !== null) {
        $mark = $pdo->prepare("UPDATE $table SET record_status='superseded', superseded_by_id=:new WHERE id=:old AND record_status='active'");
        $mark->execute([':new'=>$newId, ':old'=>$supersedesId]);
        if ($mark->rowCount() !== 1) throw new RuntimeException('Catatan koreksi diproses bersamaan.');
    }
    $pdo->commit();
    $zone = new DateTimeZone('Asia/Jakarta');
    $measurement = ['id'=>$newId, 'station_id'=>$id, $valueKey=>(float)$value, 'measured_at'=>$time->setTimezone($zone)->format('Y-m-d\\TH:i:sP'),
        'recorded_at'=>(new DateTimeImmutable('now', new DateTimeZone('UTC')))->setTimezone($zone)->format('Y-m-d\\TH:i:sP'),
        'source_name'=>$source, 'is_training'=>$isTraining, 'supersedes_id'=>$supersedesId, 'correction_reason'=>$reason];
    if ($isRainfall) {
        $measurement['period_start'] = $periodStart->setTimezone($zone)->format('Y-m-d\\TH:i:sP');
        $measurement['period_end'] = $periodEnd->setTimezone($zone)->format('Y-m-d\\TH:i:sP');
    }
    json_response(201, ['success'=>true, 'measurement'=>$measurement]);
} catch (Throwable $error) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) $pdo->rollBack();
    json_response(500, ['success'=>false, 'message'=>'Pengukuran gagal disimpan.']);
}

