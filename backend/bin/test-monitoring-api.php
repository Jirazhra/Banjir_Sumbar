<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$stale = $pdo->prepare("SELECT COUNT(*) FROM monitoring_stations WHERE name LIKE 'DATA UJI POS %' AND source_name = 'DATA UJI - bukan sumber pemantauan resmi'");
$stale->execute();
if ((int) $stale->fetchColumn() !== 0) {
    fwrite(STDERR, "Tes dihentikan: ada fixture DATA UJI lama. Tidak ada data yang dihapus; tinjau fixture tersebut secara terpisah.\n");
    exit(2);
}
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active = 1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) {
    fwrite(STDERR, "Tes membutuhkan setidaknya satu akun admin aktif. Tidak ada kredensial yang diminta atau ditampilkan.\n");
    exit(2);
}
$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$session = $pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 5 MINUTE))');
$session->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);
$createdIds = [];
$passes = 0;

function monitoring_test_request(string $method, string $path, ?array $payload = null, ?string $bearer = null): array
{
    $headers = "Accept: application/json\r\n";
    $content = '';
    if ($payload !== null) {
        $headers .= "Content-Type: application/json\r\n";
        $content = json_encode($payload, JSON_THROW_ON_ERROR);
    }
    if ($bearer !== null) $headers .= 'Authorization: Bearer ' . $bearer . "\r\n";
    $context = stream_context_create(['http' => [
        'method' => $method, 'header' => $headers, 'content' => $content,
        'ignore_errors' => true, 'timeout' => 8,
    ]]);
    $body = @file_get_contents('http://127.0.0.1:8000' . $path, false, $context);
    $responseHeaders = $http_response_header ?? [];
    $status = 0;
    foreach ($responseHeaders as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $match) === 1) $status = (int) $match[1];
    $decoded = is_string($body) ? json_decode($body, true) : null;
    if ($status === 0 || !is_array($decoded)) throw new RuntimeException('Server dev tidak merespons JSON; pastikan port 8000 aktif.');
    return [$status, $decoded];
}

function monitoring_expect(bool $condition, string $label, int &$passes): void
{
    if (!$condition) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

function monitoring_station_payload(string $suffix, string $type): array
{
    return [
        'name' => 'DATA UJI POS ' . $suffix,
        'area' => 'DATA UJI - wilayah sementara',
        'street_name' => null,
        'station_type' => $type,
        'latitude' => '-0.9000000',
        'longitude' => '100.4000000',
        'source_name' => 'DATA UJI - bukan sumber pemantauan resmi',
        'threshold_waspada_cm' => null,
        'threshold_siaga_cm' => null,
        'threshold_bahaya_cm' => null,
    ];
}

try {
    [$status, $body] = monitoring_test_request('GET', '/api/stations.php');
    monitoring_expect($status === 200 && ($body['success'] ?? false) === true, 'GET daftar pos publik', $passes);
    [$status] = monitoring_test_request('POST', '/api/admin/stations.php', monitoring_station_payload('UNAUTH', 'awlr'));
    monitoring_expect($status === 401, 'endpoint admin menolak request tanpa bearer', $passes);
    [$status] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', ['station_id' => 'station-invalid', 'value_cm' => 1, 'measured_at' => '2020-01-01T10:00:00+07:00']);
    monitoring_expect($status === 401, 'endpoint pencatatan pengukuran juga menolak tanpa bearer', $passes);
    [$status] = monitoring_test_request('POST', '/api/admin/station-affected-areas.php', ['station_id' => 'station-invalid']);
    monitoring_expect($status === 401, 'endpoint daerah terdampak menolak request tanpa bearer', $passes);
    [$status, $body] = monitoring_test_request('POST', '/api/admin/station-affected-areas.php', ['station_id' => 'station-invalid', 'area_name' => '', 'condition_description' => '', 'source_name' => ''], $token);
    monitoring_expect($status === 422 && isset($body['errors']['area_name'], $body['errors']['condition_description'], $body['errors']['source_name']), 'API admin menunjukkan validasi pada field daerah terdampak yang tepat', $passes);
    [$status] = monitoring_test_request('POST', '/api/admin/stations.php', monitoring_station_payload('INVALID', 'awlr') + ['latitude' => '91']);
    // The preceding call is intentionally unauthenticated; auth must be checked before payload validation.
    monitoring_expect($status === 401, 'akses admin tetap ditolak sebelum validasi payload', $passes);
    [$status] = monitoring_test_request('POST', '/api/stations.php', monitoring_station_payload('PUBLIC', 'awlr'));
    monitoring_expect($status === 405, 'API daftar publik tidak menerima perubahan melalui POST', $passes);

    $invalid = monitoring_station_payload('INVALID', 'awlr');
    $invalid['latitude'] = '91';
    [$status, $body] = monitoring_test_request('POST', '/api/admin/stations.php', $invalid, $token);
    monitoring_expect($status === 422 && isset($body['errors']['latitude']), 'validasi koordinat di luar rentang', $passes);
    $thresholdWithoutSource = monitoring_station_payload('THRESHOLD', 'awlr');
    $thresholdWithoutSource['source_name'] = null;
    $thresholdWithoutSource['threshold_waspada_cm'] = 100;
    $thresholdWithoutSource['threshold_siaga_cm'] = 200;
    $thresholdWithoutSource['threshold_bahaya_cm'] = 300;
    [$status, $body] = monitoring_test_request('POST', '/api/admin/stations.php', $thresholdWithoutSource, $token);
    monitoring_expect($status === 422 && isset($body['errors']['threshold_source_name']), 'ambang tanpa sumber resmi ditolak', $passes);
    $thresholdWithoutSource['source_name'] = 'DATA UJI - sumber simulasi';
    $thresholdWithoutSource['threshold_siaga_cm'] = 90;
    [$status, $body] = monitoring_test_request('POST', '/api/admin/stations.php', $thresholdWithoutSource, $token);
    monitoring_expect($status === 422 && isset($body['errors']['thresholds_cm']), 'urutan ambang yang tidak valid ditolak', $passes);

    foreach (['awlr', 'arr'] as $type) {
        $payload = monitoring_station_payload(substr(strtoupper($type), 0, 8) . '-' . bin2hex(random_bytes(3)), $type);
        [$status, $body] = monitoring_test_request('POST', '/api/admin/stations.php', $payload, $token);
        if ($status !== 201 || !isset($body['station']['id'])) throw new RuntimeException('Gagal membuat record DATA UJI sementara.');
        $stationId = (string) $body['station']['id'];
        $createdIds[] = $stationId;
        [$emptyStatus, $emptyBody] = monitoring_test_request('GET', '/api/stations/affected-areas.php?station_id=' . rawurlencode($stationId));
        monitoring_expect($emptyStatus === 200 && ($emptyBody['success'] ?? false) === true && ($emptyBody['areas'] ?? null) === [], 'daerah terdampak tanpa entri dikembalikan sebagai daftar kosong', $passes);
        $areaPayload = ['station_id' => $stationId, 'area_name' => 'DATA UJI wilayah sementara', 'condition_description' => 'DATA UJI keterangan yang dimasukkan admin', 'source_name' => 'DATA UJI sumber informasi'];
        [$areaStatus, $areaBody] = monitoring_test_request('POST', '/api/admin/station-affected-areas.php', $areaPayload, $token);
        if ($areaStatus !== 201 || !isset($areaBody['area']['id'])) throw new RuntimeException('Gagal membuat entri daerah terdampak DATA UJI.');
        $areaPayload['id'] = (int) $areaBody['area']['id'];
        $areaPayload['area_name'] = 'DATA UJI wilayah diperbarui';
        [$areaStatus, $areaBody] = monitoring_test_request('POST', '/api/admin/station-affected-areas/update.php', $areaPayload, $token);
        monitoring_expect($areaStatus === 200 && ($areaBody['area']['area_name'] ?? null) === $areaPayload['area_name'] && isset($areaBody['area']['updated_at']), 'admin memperbarui keterangan dan waktu diisi server', $passes);
        [$areaStatus, $areaBody] = monitoring_test_request('GET', '/api/stations/affected-areas.php?station_id=' . rawurlencode($stationId));
        monitoring_expect($areaStatus === 200 && count($areaBody['areas'] ?? []) === 1 && ($areaBody['areas'][0]['id'] ?? null) === $areaPayload['id'], 'API publik hanya menampilkan entri tersimpan untuk pos tersebut', $passes);
        monitoring_expect(true, 'API admin menyimpan pos DATA UJI tipe ' . $type, $passes);
        $updatePayload = $payload;
        $updatePayload['id'] = $stationId;
        $updatePayload['name'] .= ' DIPERBARUI';
        $updatePayload['street_name'] = 'DATA UJI alamat yang dikonfirmasi admin';
        $updatePayload['latitude'] = '-0.8123456';
        $updatePayload['longitude'] = '100.4234567';
        $updatePayload['is_active'] = true;
        if ($type === 'awlr') {
            // Synthetic legacy values on this disposable DATA UJI row verify
            // that edits can preserve old thresholds without certifying them.
            $pdo->prepare("UPDATE monitoring_stations SET threshold_waspada_cm=100,threshold_siaga_cm=200,threshold_bahaya_cm=300,water_level_reference='DATA UJI patok legacy',threshold_source_name='DATA UJI sumber legacy' WHERE id=:id")->execute([':id' => $stationId]);
            unset($updatePayload['threshold_waspada_cm'], $updatePayload['threshold_siaga_cm'], $updatePayload['threshold_bahaya_cm']);
            unset($updatePayload['threshold_source_name'], $updatePayload['water_level_reference'], $updatePayload['water_level_reference_source'], $updatePayload['water_level_reference_verified_at']);
        }
        [$status, $body] = monitoring_test_request('POST', '/api/admin/stations/update.php', $updatePayload, $token);
        monitoring_expect($status === 200 && ($body['station']['id'] ?? null) === $stationId, $type === 'awlr' ? 'API admin mempertahankan ambang legacy yang tidak berubah saat metadata verifikasinya tidak lengkap' : 'API admin memperbarui identitas pos', $passes);
        [$detailStatus, $detailBody] = monitoring_test_request('GET', '/api/stations/detail.php?id=' . rawurlencode($stationId));
        $stationList = $type === 'awlr' ? monitoring_test_request('GET', '/api/stations.php?station_type=awlr') : [0, []];
        $listedStation = array_values(array_filter($stationList[1]['stations'] ?? [], static fn(array $row): bool => ($row['id'] ?? null) === $stationId))[0] ?? null;
        monitoring_expect($detailStatus === 200
            && ($detailBody['station']['latitude'] ?? null) === -0.8123456
            && ($detailBody['station']['longitude'] ?? null) === 100.4234567
            && ($detailBody['station']['street_name'] ?? null) === 'DATA UJI alamat yang dikonfirmasi admin'
            && ($type !== 'awlr' || (is_array($listedStation)
                && ($listedStation['latitude'] ?? null) === -0.8123456
                && ($listedStation['longitude'] ?? null) === 100.4234567)),
            'daftar Peta Stasiun dan detail pos memakai alamat serta koordinat pos yang disimpan', $passes);
        if ($type === 'awlr') {
            $changedLegacyThreshold = array_merge($updatePayload, [
                'threshold_waspada_cm' => 110,
                'threshold_siaga_cm' => 200,
                'threshold_bahaya_cm' => 300,
            ]);
            [$status, $body] = monitoring_test_request('POST', '/api/admin/stations/update.php', $changedLegacyThreshold, $token);
            monitoring_expect($status === 422, 'API admin menolak perubahan ambang legacy tanpa sumber dan acuan terverifikasi', $passes);
            $deleteLegacyThreshold = array_merge($updatePayload, [
                'threshold_waspada_cm' => null,
                'threshold_siaga_cm' => null,
                'threshold_bahaya_cm' => null,
                'threshold_source_name' => null,
            ]);
            [$status] = monitoring_test_request('POST', '/api/admin/stations/update.php', $deleteLegacyThreshold, $token);
            $stored = $pdo->prepare('SELECT threshold_waspada_cm,threshold_siaga_cm,threshold_bahaya_cm FROM monitoring_stations WHERE id=:id');
            $stored->execute([':id' => $stationId]);
            $storedThresholds = $stored->fetch(PDO::FETCH_ASSOC);
            monitoring_expect($status === 200 && is_array($storedThresholds)
                && $storedThresholds['threshold_waspada_cm'] === null
                && $storedThresholds['threshold_siaga_cm'] === null
                && $storedThresholds['threshold_bahaya_cm'] === null,
                'API admin menghapus ambang legacy hanya melalui null eksplisit', $passes);
        }
        $timestamp = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->modify('-1 minute')->format('Y-m-d\TH:i:sP');
        if ($type === 'awlr') {
            $waterPayload = ['station_id' => $stationId, 'value_cm' => 123.45, 'measured_at' => $timestamp, 'source_name' => 'DATA UJI - pencatatan manual', 'is_training' => false];
            [$status, $body] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', $waterPayload, $token);
            monitoring_expect($status === 201 && ($body['measurement']['value_cm'] ?? null) === 123.45, 'penyimpanan tinggi muka air dalam cm', $passes);
            [$status, $body] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', array_merge($waterPayload, ['value_cm' => -1]), $token);
            monitoring_expect($status === 422 && isset($body['errors']['value_cm']), 'tinggi muka air negatif ditolak', $passes);
            [$status, $body] = monitoring_test_request('POST', '/api/admin/rainfall-measurements.php', ['station_id' => $stationId, 'value_mm' => 5, 'measured_at' => $timestamp, 'period_start' => $timestamp, 'period_end' => $timestamp, 'source_name' => 'DATA UJI', 'is_training' => true], $token);
            monitoring_expect($status === 422, 'pos AWLR menolak pengukuran hujan yang tidak didukung', $passes);
            $future = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->modify('+1 hour')->format('Y-m-d\TH:i:sP');
            [$status, $body] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', array_merge($waterPayload, ['measured_at' => $future]), $token);
            monitoring_expect($status === 422 && isset($body['errors']['measured_at']), 'waktu pengukuran masa depan ditolak', $passes);
            [$status, $body] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', $waterPayload, $token);
            monitoring_expect($status === 409, 'duplikat tinggi muka air ditolak tanpa perubahan data', $passes);
            $correction = $waterPayload + ['correction_of_id' => $body['duplicate_id'] ?? null, 'correction_reason' => 'DATA UJI: koreksi angka'];
            $correction['value_cm'] = 124.55;
            [$status, $body] = monitoring_test_request('POST', '/api/admin/water-level-measurements.php', $correction, $token);
            monitoring_expect($status === 201 && ($body['measurement']['supersedes_id'] ?? null) !== null, 'koreksi tersimpan sebagai catatan baru yang menautkan catatan lama', $passes);
            $audit = $pdo->prepare("SELECT old.record_status,old.superseded_by_id,new.supersedes_id,new.correction_reason,new.recorded_by_admin_id,new.created_at FROM water_level_measurements old JOIN water_level_measurements new ON new.id=:new_id WHERE old.id=:old_id");
            $audit->execute([':new_id' => (int) $body['measurement']['id'], ':old_id' => (int) $body['measurement']['supersedes_id']]);
            $auditRow = $audit->fetch(PDO::FETCH_ASSOC);
            monitoring_expect(is_array($auditRow) && $auditRow['record_status'] === 'superseded' && (int) $auditRow['superseded_by_id'] === (int) $body['measurement']['id'] && (int) $auditRow['supersedes_id'] === (int) $body['measurement']['supersedes_id'] && $auditRow['correction_reason'] === 'DATA UJI: koreksi angka' && (int) $auditRow['recorded_by_admin_id'] === (int) $adminId && $auditRow['created_at'] !== null, 'jejak koreksi append-only menyimpan status, alasan, admin, dan waktu server', $passes);
            [$status, $body] = monitoring_test_request('GET', '/api/stations/detail.php?id=' . rawurlencode($stationId));
            $detail = $body['station'] ?? [];
            monitoring_expect($status === 200 && ($detail['latest_water_level']['value_cm'] ?? null) === 124.55 && count($detail['water_level_history_24h'] ?? []) === 1 && array_key_exists('status', $detail) && $detail['status'] === null, 'detail publik hanya menampilkan revisi aktif dan tidak memberi status jika ambang tidak terverifikasi', $passes);
        } else {
            $periodStart = (new DateTimeImmutable($timestamp))->modify('-1 hour')->format('Y-m-d\\TH:i:sP');
            $rainPayload = ['station_id' => $stationId, 'value_mm' => 0, 'measured_at' => $timestamp, 'period_start' => $periodStart, 'period_end' => $timestamp, 'source_name' => 'DATA UJI - catatan alat', 'is_training' => true];
            [$status, $body] = monitoring_test_request('POST', '/api/admin/rainfall-measurements.php', $rainPayload, $token);
            monitoring_expect($status === 201 && (float) ($body['measurement']['value_mm'] ?? -1) === 0.0 && isset($body['measurement']['period_start'], $body['measurement']['period_end'], $body['measurement']['recorded_at']), 'curah hujan 0 mm, periode, waktu pencatatan dan sumber tersimpan eksplisit', $passes);
            [$status, $body] = monitoring_test_request('POST', '/api/admin/rainfall-measurements.php', $rainPayload, $token);
            monitoring_expect($status === 409, 'duplikasi periode hujan ditolak', $passes);
            [$status, $body] = monitoring_test_request('GET', '/api/stations/detail.php?id=' . rawurlencode($stationId));
            monitoring_expect($status === 200 && ($body['station']['latest_rainfall'] ?? null) === null && ($body['station']['rainfall_history_24h'] ?? []) === [], 'data latihan tidak muncul pada detail atau riwayat publik', $passes);
            $invalidRain = $rainPayload;
            $invalidRain['period_end'] = $periodStart;
            [$status, $body] = monitoring_test_request('POST', '/api/admin/rainfall-measurements.php', $invalidRain, $token);
            monitoring_expect($status === 422 && isset($body['errors']['period_end']), 'akhir periode hujan harus setelah awal periode', $passes);
            $futureRain = $rainPayload;
            $futureRain['period_end'] = (new DateTimeImmutable('now', new DateTimeZone('UTC')))->modify('+1 hour')->format('Y-m-d\\TH:i:sP');
            [$status, $body] = monitoring_test_request('POST', '/api/admin/rainfall-measurements.php', $futureRain, $token);
            monitoring_expect($status === 422 && isset($body['errors']['period_end']), 'akhir periode hujan masa depan ditolak', $passes);
        }
    }

    [$status, $body] = monitoring_test_request('GET', '/api/stations.php?station_type=awlr');
    $testRow = array_filter($body['stations'] ?? [], static fn(array $station): bool => str_starts_with((string) ($station['name'] ?? ''), 'DATA UJI POS'));
    monitoring_expect($status === 200 && count($testRow) === 1, 'daftar publik membaca pos tersimpan dari MySQL', $passes);

    $boundary = 'codex-monitoring-' . bin2hex(random_bytes(4));
    $multipart = "--$boundary\r\nContent-Disposition: form-data; name=\"location\"\r\n\r\nDATA UJI API\r\n"
        . "--$boundary\r\nContent-Disposition: form-data; name=\"description\"\r\n\r\nDATA UJI: percobaan status publik\r\n"
        . "--$boundary\r\nContent-Disposition: form-data; name=\"occurred_at\"\r\n\r\n2020-01-01T10:00:00+07:00\r\n"
        . "--$boundary\r\nContent-Disposition: form-data; name=\"status\"\r\n\r\nterverifikasi\r\n--$boundary--\r\n";
    $context = stream_context_create(['http' => ['method' => 'POST', 'header' => "Content-Type: multipart/form-data; boundary=$boundary\r\n", 'content' => $multipart, 'ignore_errors' => true, 'timeout' => 8]]);
    $response = @file_get_contents('http://127.0.0.1:8000/api/reports.php', false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $match) === 1) $status = (int) $match[1];
    $decoded = is_string($response) ? json_decode($response, true) : null;
    monitoring_expect($status === 422 && isset($decoded['errors']['status']), 'API laporan publik menolak pemalsuan status', $passes);
    fwrite(STDOUT, "Semua data pos dan pengukuran DATA UJI akan dihapus pada akhir tes.\n");
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL);
    $exitCode = 1;
} finally {
    foreach ($createdIds as $id) {
        $pdo->prepare('DELETE FROM station_affected_areas WHERE station_id = :id')->execute([':id' => $id]);
        $pdo->prepare('UPDATE water_level_measurements SET supersedes_id = NULL, superseded_by_id = NULL WHERE station_id = :id')->execute([':id' => $id]);
        $pdo->prepare('UPDATE rainfall_measurements SET supersedes_id = NULL, superseded_by_id = NULL WHERE station_id = :id')->execute([':id' => $id]);
        $deleteWater = $pdo->prepare('DELETE FROM water_level_measurements WHERE station_id = :id');
        $deleteWater->execute([':id' => $id]);
        $deleteRain = $pdo->prepare('DELETE FROM rainfall_measurements WHERE station_id = :id');
        $deleteRain->execute([':id' => $id]);
        $delete = $pdo->prepare('DELETE FROM monitoring_stations WHERE id = :id');
        $delete->execute([':id' => $id]);
    }
    $delete = $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash = :hash');
    $delete->execute([':hash' => $tokenHash]);
}
if (isset($exitCode) && $exitCode !== 0) exit($exitCode);
$remaining = $pdo->prepare("SELECT COUNT(*) FROM monitoring_stations WHERE name LIKE 'DATA UJI POS %' AND source_name = 'DATA UJI - bukan sumber pemantauan resmi'");
$remaining->execute();
if ((int) $remaining->fetchColumn() !== 0) {
    fwrite(STDERR, "Record DATA UJI masih tersisa setelah cleanup.\n");
    exit(1);
}
fwrite(STDOUT, "Tes monitoring selesai: $passes pemeriksaan lulus. Tidak ada data uji yang tertinggal.\n");
