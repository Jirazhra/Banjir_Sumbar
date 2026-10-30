<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$endpoint = rtrim((string) (getenv('REPORT_API_TEST_BASE_URL') ?: 'http://127.0.0.1:8001'), '/') . '/api/reports.php';
$testTag = bin2hex(random_bytes(6));
$testLocation = 'DATA UJI koordinat ' . $testTag;
$testDescription = 'DATA UJI pengiriman foto serta koordinat ' . $testTag;
$photoBytes = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/XioAAAAASUVORK5CYII=', true);
if (!is_string($photoBytes)) throw new RuntimeException('PNG fixture invalid.');
$tempPhoto = tempnam(sys_get_temp_dir(), 'report-test-');
if ($tempPhoto === false || file_put_contents($tempPhoto, $photoBytes) === false) throw new RuntimeException('Cannot create photo fixture.');
$tempInvalidPhoto = tempnam(sys_get_temp_dir(), 'report-test-invalid-');
if ($tempInvalidPhoto === false || file_put_contents($tempInvalidPhoto, 'DATA UJI: bukan isi gambar.') === false) throw new RuntimeException('Cannot create invalid photo fixture.');
$pdo = database_connection();
$createdIds = [];
$createdPaths = [];
$failures = [];
$legacyBefore = (int) $pdo->query('SELECT COUNT(*) FROM reports WHERE latitude IS NULL AND longitude IS NULL')->fetchColumn();

/** @return array{int,array<string,mixed>} */
function report_api_test_post(string $endpoint, string $photoPath, ?array $coordinates, string $location, string $description, string $mime = 'image/png'): array
{
    $fields = [
        'location' => $location,
        'description' => $description,
        'occurred_at' => '2020-01-01T10:30:00+07:00',
    ];
    if ($coordinates !== null) {
        $fields['latitude'] = (string) $coordinates[0];
        $fields['longitude'] = (string) $coordinates[1];
    }
    $fields['photo'] = new CURLFile($photoPath, $mime, 'data-uji.png');
    $curl = curl_init($endpoint);
    curl_setopt_array($curl, [CURLOPT_POST => true, CURLOPT_POSTFIELDS => $fields, CURLOPT_RETURNTRANSFER => true, CURLOPT_TIMEOUT => 30]);
    $body = curl_exec($curl);
    $status = (int) curl_getinfo($curl, CURLINFO_RESPONSE_CODE);
    curl_close($curl);
    $decoded = is_string($body) ? json_decode($body, true) : null;
    if (!is_array($decoded) && is_string($body)) {
        $jsonStart = strpos($body, '{');
        if ($jsonStart !== false) $decoded = json_decode(substr($body, $jsonStart), true);
    }
    return [$status, is_array($decoded) ? $decoded : [], is_string($body) ? strlen($body) : -1, json_last_error_msg()];
}

function report_api_test_expect(bool $condition, string $label, array &$failures): void
{
    fwrite($condition ? STDOUT : STDERR, ($condition ? 'PASS ' : 'FAIL ') . $label . "\n");
    if (!$condition) $failures[] = $label;
}

try {
    foreach ([
        'tanpa-koordinat' => null,
        'dengan-koordinat' => [-0.9471, 100.3543],
    ] as $case => $coordinates) {
        [$status, $body, $responseBytes, $jsonError] = report_api_test_post($endpoint, $tempPhoto, $coordinates, $testLocation, $testDescription);
        $id = $body['report']['id'] ?? null;
        if ($status !== 201 || !is_string($id)) fwrite(STDERR, "  HTTP $status response_bytes=$responseBytes json=$jsonError response_keys=" . implode(',', array_keys($body)) . "\n");
        report_api_test_expect($status === 201 && is_string($id), "POST $case menerima foto", $failures);
        if ($status !== 201 || !is_string($id)) continue;
        $createdIds[] = $id;
        $select = $pdo->prepare('SELECT latitude, longitude, photo_path FROM reports WHERE id = :id');
        $select->execute([':id' => $id]);
        $row = $select->fetch();
        if (!is_array($row)) {
            report_api_test_expect(false, "simpan $case", $failures);
            continue;
        }
        $createdPaths[] = (string) $row['photo_path'];
        $storedPoint = $coordinates === null
            ? $row['latitude'] === null && $row['longitude'] === null
            : abs((float) $row['latitude'] - $coordinates[0]) < 0.0000001 && abs((float) $row['longitude'] - $coordinates[1]) < 0.0000001;
        report_api_test_expect($storedPoint, "simpan $case", $failures);
        $photoUrl = str_replace('/api/reports.php', '/api/report-photo.php?id=' . rawurlencode($id), $endpoint);
        $photoResponse = @file_get_contents($photoUrl);
        report_api_test_expect(is_string($photoResponse) && str_starts_with($photoResponse, "\x89PNG\r\n\x1a\n"), "foto $case dapat dibaca", $failures);
        $listBody = @file_get_contents($endpoint);
        $list = is_string($listBody) ? json_decode($listBody, true) : null;
        $record = null;
        foreach (($list['reports'] ?? []) as $candidate) if (($candidate['id'] ?? null) === $id) $record = $candidate;
        report_api_test_expect(is_array($record)
            && ($record['latitude'] ?? null) === null
            && ($record['longitude'] ?? null) === null, "GET publik menyembunyikan titik belum terverifikasi ($case)", $failures);
        if ($coordinates !== null) {
            $verifyFixture = $pdo->prepare("UPDATE reports SET status = 'terverifikasi' WHERE id = :id");
            $verifyFixture->execute([':id' => $id]);
            $verifiedBody = @file_get_contents($endpoint);
            $verifiedList = is_string($verifiedBody) ? json_decode($verifiedBody, true) : null;
            $verifiedRecord = null;
            foreach (($verifiedList['reports'] ?? []) as $candidate) if (($candidate['id'] ?? null) === $id) $verifiedRecord = $candidate;
            report_api_test_expect(is_array($verifiedRecord)
                && abs((float) $verifiedRecord['latitude'] - $coordinates[0]) < 0.0000001
                && abs((float) $verifiedRecord['longitude'] - $coordinates[1]) < 0.0000001, 'GET publik mengembalikan titik yang sama setelah status terverifikasi', $failures);
        }
    }
    [$invalidStatus, $invalidBody] = report_api_test_post($endpoint, $tempInvalidPhoto, null, $testLocation, $testDescription, 'text/plain');
    report_api_test_expect($invalidStatus === 422 && isset($invalidBody['errors']['photo']), 'file bukan gambar ditolak pada field foto', $failures);
    $testRecordCount = $pdo->prepare('SELECT COUNT(*) FROM reports WHERE location = :location AND description = :description');
    $testRecordCount->execute([':location' => $testLocation, ':description' => $testDescription]);
    report_api_test_expect((int) $testRecordCount->fetchColumn() === 2, 'file bukan gambar tidak membuat laporan', $failures);
    $legacyAfter = (int) $pdo->query('SELECT COUNT(*) FROM reports WHERE latitude IS NULL AND longitude IS NULL')->fetchColumn();
    report_api_test_expect($legacyAfter >= $legacyBefore, 'laporan lama tetap tanpa koordinat buatan', $failures);
} finally {
    $findTestRows = $pdo->prepare('SELECT id, photo_path FROM reports WHERE location = :location AND description = :description');
    $findTestRows->execute([':location' => $testLocation, ':description' => $testDescription]);
    foreach ($findTestRows->fetchAll() as $row) {
        $createdIds[] = (string) $row['id'];
        $createdPaths[] = (string) $row['photo_path'];
    }
    $createdIds = array_values(array_unique($createdIds));
    if ($createdIds !== []) {
        $delete = $pdo->prepare('DELETE FROM reports WHERE id = :id');
        foreach ($createdIds as $id) $delete->execute([':id' => $id]);
    }
    $storage = dirname(__DIR__) . '/storage/';
    $reportsRoot = realpath($storage . 'reports');
    foreach ($createdPaths as $path) {
        $candidate = realpath($storage . $path);
        if ($candidate !== false && $reportsRoot !== false && str_starts_with($candidate, $reportsRoot . DIRECTORY_SEPARATOR)) @unlink($candidate);
    }
    @unlink($tempPhoto);
    @unlink($tempInvalidPhoto);
}
exit($failures === [] ? 0 : 1);
