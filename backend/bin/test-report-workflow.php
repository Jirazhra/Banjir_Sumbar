<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$apiBase = rtrim((string) (getenv('REPORT_WORKFLOW_TEST_API_BASE_URL') ?: 'http://127.0.0.1:8001'), '/');
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active=1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) {
    fwrite(STDERR, "Tes memerlukan akun admin aktif.\n");
    exit(2);
}

$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 5 MINUTE))')
    ->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);

$tag = strtoupper(bin2hex(random_bytes(8)));
$fixtures = [
    'verified' => [
        'location' => 'DATA UJI Laporan Verifikasi ' . $tag,
        'description' => 'DATA UJI alur verifikasi laporan ' . $tag,
        'status' => 'terverifikasi',
    ],
    'rejected' => [
        'location' => 'DATA UJI Laporan Penolakan ' . $tag,
        'description' => 'DATA UJI alur penolakan laporan ' . $tag,
        'status' => 'ditolak',
    ],
];
$photo = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/XioAAAAASUVORK5CYII=', true);
if (!is_string($photo)) throw new RuntimeException('Fixture gambar sintetis tidak valid.');
$tempPhoto = tempnam(sys_get_temp_dir(), 'report-workflow-');
if ($tempPhoto === false || file_put_contents($tempPhoto, $photo) === false) throw new RuntimeException('Tidak dapat menyiapkan gambar sintetis.');

function report_workflow_request(string $method, string $path, ?array $fields = null, ?string $token = null, ?string $photoPath = null): array
{
    $headers = ['Accept: application/json'];
    $url = $GLOBALS['report_workflow_api_base'] . $path;
    $handle = curl_init($url);
    if ($method === 'POST' && $photoPath !== null) {
        $payload = $fields ?? [];
        $payload['photo'] = new CURLFile($photoPath, 'image/png', 'DATA-UJI.png');
        curl_setopt($handle, CURLOPT_POSTFIELDS, $payload);
    } elseif ($method === 'POST') {
        $headers[] = 'Content-Type: application/json';
        curl_setopt($handle, CURLOPT_POSTFIELDS, json_encode($fields ?? [], JSON_THROW_ON_ERROR));
    }
    if ($token !== null) $headers[] = 'Authorization: Bearer ' . $token;
    curl_setopt_array($handle, [
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_HTTPHEADER => $headers,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_TIMEOUT => 20,
    ]);
    $raw = curl_exec($handle);
    $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
    curl_close($handle);
    $body = is_string($raw) ? json_decode($raw, true) : null;
    return [$status, is_array($body) ? $body : []];
}

function report_workflow_expect(bool $ok, string $label, int &$passes): void
{
    if (!$ok) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

function report_workflow_list_record(array $rows, string $id): ?array
{
    foreach ($rows as $row) if (($row['id'] ?? null) === $id) return $row;
    return null;
}

$GLOBALS['report_workflow_api_base'] = $apiBase;
$passes = 0;
$created = [];
$attemptedCases = [];
$exitCode = 0;
try {
    foreach ($fixtures as $case => $fixture) {
        $collision = $pdo->prepare('SELECT COUNT(*) FROM reports WHERE location=:location AND description=:description');
        $collision->execute([':location' => $fixture['location'], ':description' => $fixture['description']]);
        if ((int) $collision->fetchColumn() !== 0) throw new RuntimeException('Tag fixture sudah ada; tes dibatalkan tanpa mengubah data.');

        $attemptedCases[$case] = true;
        [$status, $receipt] = report_workflow_request('POST', '/api/reports.php', [
            'location' => $fixture['location'],
            'description' => $fixture['description'],
            'occurred_at' => '2020-01-01T10:30:00+07:00',
            'flood_depth_cm' => '12.5',
        ], null, $tempPhoto);
        $id = $receipt['report']['id'] ?? null;
        if ($status !== 201 || !is_string($id)) throw new RuntimeException('Submit laporan DATA UJI tidak mendapat tanda terima HTTP 201.');
        $created[$id] = $fixture;
        report_workflow_expect(($receipt['success'] ?? false) === true && ($receipt['report']['status'] ?? null) === 'menunggu', "pengguna mengirim laporan $case dan menerima status awal dari server", $passes);

        $stored = $pdo->prepare('SELECT status,photo_path FROM reports WHERE id=:id AND location=:location AND description=:description');
        $stored->execute([':id' => $id, ':location' => $fixture['location'], ':description' => $fixture['description']]);
        $dbRow = $stored->fetch();
        report_workflow_expect(is_array($dbRow) && $dbRow['status'] === 'menunggu' && is_file(dirname(__DIR__) . '/storage/' . $dbRow['photo_path']), 'record dan foto sintetis tersimpan di database proyek dan storage', $passes);

        [$status, $public] = report_workflow_request('GET', '/api/reports.php');
        $publicRow = report_workflow_list_record($public['reports'] ?? [], $id);
        report_workflow_expect($status === 200 && ($publicRow['status'] ?? null) === 'menunggu', 'daftar pengguna memuat status menunggu dari server', $passes);

        [$status, $admin] = report_workflow_request('GET', '/api/admin/reports.php', null, $token);
        $adminRow = report_workflow_list_record($admin['reports'] ?? [], $id);
        report_workflow_expect($status === 200 && ($adminRow['status'] ?? null) === 'menunggu', 'admin berautentikasi melihat laporan DATA UJI', $passes);

        [$status, $updated] = report_workflow_request('POST', '/api/admin/reports/status.php', [
            'report_id' => $id,
            'status' => $fixture['status'],
            'rejection_reason' => $fixture['status'] === 'ditolak' ? 'DATA UJI alasan penolakan.' : null,
        ], $token);
        report_workflow_expect($status === 200 && ($updated['report']['status'] ?? null) === $fixture['status'], "admin menetapkan status {$fixture['status']}", $passes);

        [$status, $publicReload] = report_workflow_request('GET', '/api/reports.php');
        $publicAfter = report_workflow_list_record($publicReload['reports'] ?? [], $id);
        report_workflow_expect($status === 200 && ($publicAfter['status'] ?? null) === $fixture['status'], 'status pengguna berubah setelah daftar dimuat ulang', $passes);

        [$status, $adminReload] = report_workflow_request('GET', '/api/admin/reports.php', null, $token);
        $adminAfter = report_workflow_list_record($adminReload['reports'] ?? [], $id);
        report_workflow_expect($status === 200 && ($adminAfter['status'] ?? null) === $fixture['status'], 'status akhir terbaca kembali pada daftar admin', $passes);
    }
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes alur laporan berhenti: ' . $error->getMessage() . PHP_EOL);
    $exitCode = 1;
} finally {
    foreach ($fixtures as $case => $fixture) {
        if (!isset($attemptedCases[$case])) continue;
        $find = $pdo->prepare('SELECT id,photo_path FROM reports WHERE location=:location AND description=:description');
        $find->execute([':location' => $fixture['location'], ':description' => $fixture['description']]);
        foreach ($find->fetchAll() as $row) {
            $id = (string) $row['id'];
            if (isset($created[$id]) && $created[$id] !== $fixture) continue;
            $delete = $pdo->prepare('DELETE FROM reports WHERE id=:id AND location=:location AND description=:description');
            $delete->execute([':id' => $id, ':location' => $fixture['location'], ':description' => $fixture['description']]);
            if ($delete->rowCount() !== 1) continue;
            $storage = dirname(__DIR__) . '/storage/';
            $root = realpath($storage . 'reports');
            $file = realpath($storage . (string) $row['photo_path']);
            if ($file !== false && $root !== false && str_starts_with($file, $root . DIRECTORY_SEPARATOR)) @unlink($file);
        }
    }
    $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash=:hash')->execute([':hash' => $tokenHash]);
    @unlink($tempPhoto);
}
if ($exitCode !== 0) exit($exitCode);
fwrite(STDOUT, "Tes alur API laporan selesai: $passes pemeriksaan lulus. Laporan/foto DATA UJI dan sesi sementara dibersihkan.\n");
