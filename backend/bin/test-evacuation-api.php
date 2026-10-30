<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';
$pdo = database_connection();
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active = 1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) {
    fwrite(STDERR, "Tes membutuhkan akun admin aktif. Tidak ada record lokasi yang dibuat.\n");
    exit(2);
}

$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$session = $pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 5 MINUTE))');
$session->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);
$suffix = strtoupper(bin2hex(random_bytes(4)));
$name = 'DATA UJI EVAKUASI ' . $suffix;
$source = 'DATA UJI - bukan sumber/verifikasi resmi';
$createdId = null;
$passes = 0;
$exitCode = 0;

function evacuation_test_request(string $method, string $path, ?array $payload = null, ?string $bearer = null): array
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
    $status = 0;
    foreach (($http_response_header ?? []) as $header) {
        if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $match) === 1) $status = (int) $match[1];
    }
    $decoded = is_string($body) ? json_decode($body, true) : null;
    if ($status === 0 || !is_array($decoded)) throw new RuntimeException('Server dev tidak merespons JSON; pastikan port 8000 aktif.');
    return [$status, $decoded];
}

function evacuation_expect(bool $condition, string $label, int &$passes): void
{
    if (!$condition) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

$payload = [
    'name' => $name,
    'location_type' => 'evacuation_point',
    'area' => 'Kota Padang',
    'subdistrict' => null,
    'address' => null,
    'latitude' => -0.95,
    'longitude' => 100.36,
    'facilities' => null,
    'capacity' => null,
    'contact' => null,
    'operating_hours' => null,
    'operational_status' => null,
    'source_name' => $source,
    'is_active' => true,
];

try {
    [$status] = evacuation_test_request('POST', '/api/admin/evacuation-geocoding.php', ['operation' => 'search', 'query' => 'Kota Padang']);
    evacuation_expect($status === 401, 'endpoint geocoding admin mewajibkan autentikasi', $passes);
    [$status] = evacuation_test_request('POST', '/api/admin/evacuation-geocoding.php', ['operation' => 'search', 'query' => 'ab'], $token);
    evacuation_expect($status === 422, 'pencarian menolak kueri terlalu pendek sebelum menghubungi layanan', $passes);
    [$status] = evacuation_test_request('POST', '/api/admin/evacuation-geocoding.php', ['operation' => 'reverse', 'latitude' => 91, 'longitude' => 100], $token);
    evacuation_expect($status === 422, 'reverse geocoding memvalidasi koordinat sebelum menghubungi layanan', $passes);

    [$status] = evacuation_test_request('POST', '/api/admin/evacuation-locations.php', $payload);
    evacuation_expect($status === 401, 'endpoint create mewajibkan autentikasi admin', $passes);

    $invalid = $payload;
    $invalid['latitude'] = 91;
    [$status, $body] = evacuation_test_request('POST', '/api/admin/evacuation-locations.php', $invalid, $token);
    evacuation_expect($status === 422 && isset($body['errors']['latitude']), 'validasi HTTP 422 mengembalikan rincian field koordinat', $passes);

    [$status, $body] = evacuation_test_request('POST', '/api/admin/evacuation-locations.php', $payload, $token);
    if ($status !== 201 || !is_string($body['location']['id'] ?? null)) {
        throw new RuntimeException('Create DATA UJI gagal, HTTP ' . $status . ': ' . (string) ($body['message'] ?? 'respons tidak valid'));
    }
    $createdId = $body['location']['id'];
    evacuation_expect(true, 'endpoint admin menyimpan DATA UJI pada koordinat Sumbar', $passes);

    [$status, $body] = evacuation_test_request('GET', '/api/evacuation-locations/detail.php?id=' . rawurlencode($createdId));
    $location = $body['location'] ?? [];
    evacuation_expect($status === 200 && ($location['id'] ?? null) === $createdId && ($location['latitude'] ?? null) === -0.95 && ($location['longitude'] ?? null) === 100.36, 'detail publik membaca ID dan koordinat yang sama', $passes);
    evacuation_expect(($location['facilities'] ?? null) === null && ($location['capacity'] ?? null) === null && ($location['operational_status'] ?? null) === null, 'field yang tidak diberikan tetap NULL tanpa data contoh', $passes);

    $editPayload = $payload;
    $editPayload['id'] = $createdId;
    $editPayload['latitude'] = -0.8123456;
    $editPayload['longitude'] = 100.4234567;
    $editPayload['address'] = 'DATA UJI alamat manual';
    [$status] = evacuation_test_request('POST', '/api/admin/evacuation-locations/update.php', $editPayload, $token);
    evacuation_expect($status === 200, 'API admin menyimpan perubahan alamat dan koordinat lokasi', $passes);
    [$status, $body] = evacuation_test_request('GET', '/api/evacuation-locations/detail.php?id=' . rawurlencode($createdId));
    $location = $body['location'] ?? [];
    evacuation_expect($status === 200 && ($location['latitude'] ?? null) === -0.8123456 && ($location['longitude'] ?? null) === 100.4234567 && ($location['address'] ?? null) === 'DATA UJI alamat manual', 'detail publik memakai koordinat dan alamat terakhir yang disimpan admin', $passes);

    [$status, $body] = evacuation_test_request('GET', '/api/admin/evacuation-locations.php', null, $token);
    $rows = $body['locations'] ?? [];
    evacuation_expect($status === 200 && count(array_filter($rows, static fn(array $row): bool => ($row['id'] ?? null) === $createdId)) === 1, 'daftar admin memuat lokasi yang baru tersimpan', $passes);
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL);
    $exitCode = 1;
} finally {
    // Remove only this run's uniquely named DATA UJI record and temporary auth session.
    $find = $pdo->prepare('SELECT id FROM evacuation_locations WHERE name = :name AND source_name = :source AND created_by_admin_id = :admin');
    $find->execute([':name' => $name, ':source' => $source, ':admin' => (int) $adminId]);
    foreach ($find->fetchAll(PDO::FETCH_COLUMN) as $testId) {
        $pdo->prepare('DELETE FROM evacuation_locations WHERE id = :id')->execute([':id' => $testId]);
    }
    $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash = :hash')->execute([':hash' => $tokenHash]);
}
if ($exitCode !== 0) exit($exitCode);
fwrite(STDOUT, "Tes API evakuasi selesai: $passes pemeriksaan lulus. Record DATA UJI serta sesi sementara dibersihkan; data sebelumnya tidak disentuh.\n");
