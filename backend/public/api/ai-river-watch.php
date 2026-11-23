<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/database.php';

$method = $_SERVER['REQUEST_METHOD'] ?? 'GET';
if ($method === 'OPTIONS') { http_response_code(204); exit; }
if (!in_array($method, ['GET', 'POST'], true)) {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success'=>false, 'message'=>'Gunakan GET atau POST.']);
}

// Local-only educational prototype; do not expose to the public internet.
$remote = (string) ($_SERVER['REMOTE_ADDR'] ?? '');
if (!in_array($remote, ['127.0.0.1', '::1'], true)) {
    json_response(403, ['success'=>false, 'message'=>'API prototipe hanya untuk localhost.']);
}

try {
    $pdo = database_connection();
    if ($method === 'GET') {
        $device = (string) ($_GET['device_id'] ?? 'prototype-01');
        if (!preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $device)) {
            json_response(422, ['success'=>false, 'message'=>'device_id tidak valid.']);
        }
        $limit = isset($_GET['limit']) ? filter_var($_GET['limit'], FILTER_VALIDATE_INT) : 20;
        if (!is_int($limit) || $limit < 1 || $limit > 100) {
            json_response(422, ['success'=>false, 'message'=>'limit harus 1-100.']);
        }
        $query = $pdo->prepare('SELECT id, device_id, height_cm, diagnostic_score, measured_at_utc, received_at_utc, source_mode FROM ai_river_watch_demo_readings WHERE device_id=:device ORDER BY measured_at_utc DESC, id DESC LIMIT :lim');
        $query->bindValue(':device', $device);
        $query->bindValue(':lim', $limit, PDO::PARAM_INT);
        $query->execute();
        $items = [];
        foreach ($query->fetchAll() as $r) {
            $items[] = [
                'id'=>(int)$r['id'], 'device_id'=>(string)$r['device_id'],
                'height_cm'=>(float)$r['height_cm'],
                'diagnostic_score'=>(float)$r['diagnostic_score'],
                'measured_at_utc'=>str_replace(' ', 'T', (string)$r['measured_at_utc']).'Z',
                'received_at_utc'=>str_replace(' ', 'T', (string)$r['received_at_utc']).'Z',
                'source_mode'=>(string)$r['source_mode'], 'is_prototype'=>true
            ];
        }
        $latest = $items[0] ?? null;
        $age = $latest === null ? null : time() - strtotime($latest['measured_at_utc']);
        json_response(200, ['success'=>true, 'prototype_only'=>true, 'device_id'=>$device,
            'latest'=>$latest, 'fresh'=>$age !== null && $age >= 0 && $age <= 15,
            'age_seconds'=>$age, 'readings'=>$items]);
    }

    $secret = (string) getenv('RIVER_WATCH_API_KEY');
    $auth = (string) ($_SERVER['HTTP_AUTHORIZATION'] ?? '');
    if (strlen($secret) < 32 || !hash_equals('Bearer '.$secret, $auth)) {
        json_response(401, ['success'=>false, 'message'=>'API key tidak cocok atau belum disetel.']);
    }
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 2048) {
        json_response(413, ['success'=>false, 'message'=>'Payload terlalu besar.']);
    }
    if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
        json_response(415, ['success'=>false, 'message'=>'Gunakan JSON.']);
    }
    $body = json_decode((string) file_get_contents('php://input'), true);
    if (!is_array($body) || array_is_list($body)) json_response(400, ['success'=>false, 'message'=>'JSON tidak valid.']);
    $device = $body['device_id'] ?? null;
    $height = $body['height_cm'] ?? null;
    $score = $body['diagnostic_score'] ?? null;
    $measured = $body['measured_at'] ?? null;
    if (!is_string($device) || !preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $device)
        || !is_numeric($height) || !is_numeric($score) || !is_string($measured)) {
        json_response(422, ['success'=>false, 'message'=>'Data pengukuran belum lengkap/valid.']);
    }
    if (!is_finite((float)$height) || (float)$height < 0 || (float)$height > 18
        || !is_finite((float)$score) || (float)$score < 0 || (float)$score > 9999) {
        json_response(422, ['success'=>false, 'message'=>'Nilai di luar jangkauan prototipe.']);
    }
    try { $date = new DateTimeImmutable($measured); } catch (Throwable) {
        json_response(422, ['success'=>false, 'message'=>'Waktu tidak valid.']);
    }
    $utc = $date->setTimezone(new DateTimeZone('UTC'));
    $seconds = $utc->getTimestamp();
    if ($seconds > time() + 5 || $seconds < time() - 30) {
        json_response(422, ['success'=>false, 'message'=>'Pembacaan tidak baru (maksimum 30 detik).']);
    }
    // Explicit camera-only + validated readings. Not an official flood alert input.
    if (($body['status'] ?? null) !== 'TERBACA' || ($body['source_mode'] ?? null) !== 'camera_clear_v2') {
        json_response(422, ['success'=>false, 'message'=>'Hanya pembacaan kamera valid yang diterima.']);
    }
    $insert = $pdo->prepare('INSERT INTO ai_river_watch_demo_readings (device_id,height_cm,diagnostic_score,measured_at_utc,source_mode) VALUES (:device,:height,:score,:measured,:source)');
    try {
        $insert->execute([':device'=>$device, ':height'=>round((float)$height,2),
            ':score'=>round((float)$score,2), ':measured'=>$utc->format('Y-m-d H:i:s'), ':source'=>'camera_clear_v2']);
    } catch (PDOException $e) {
        if ($e->getCode() === '23000') json_response(409, ['success'=>false, 'message'=>'Pengukuran ini sudah diterima.']);
        throw $e;
    }
    json_response(201, ['success'=>true, 'is_prototype'=>true, 'id'=>(int)$pdo->lastInsertId()]);
} catch (Throwable $e) {
    json_response(500, ['success'=>false, 'message'=>'Backend/database belum siap.']);
}
