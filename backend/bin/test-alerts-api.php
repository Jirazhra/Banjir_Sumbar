<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';
$pdo = database_connection();
$GLOBALS['alerts_test_api_base_url'] = rtrim((string) (getenv('ALERTS_TEST_API_BASE_URL') ?: 'http://127.0.0.1:8001'), '/');
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active = 1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) {
    fwrite(STDERR, "Tes memerlukan admin aktif; tidak ada akun atau kredensial yang dibuat.\n");
    exit(2);
}
$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 5 MINUTE))')->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);
$id = null;
$passes = 0;

function alerts_test_request(string $method, string $path, ?array $payload = null, ?string $bearer = null): array
{
    $headers = "Accept: application/json\r\n";
    $content = '';
    if ($payload !== null) {
        $headers .= "Content-Type: application/json\r\n";
        $content = json_encode($payload, JSON_THROW_ON_ERROR);
    }
    if ($bearer !== null) $headers .= 'Authorization: Bearer ' . $bearer . "\r\n";
    $context = stream_context_create(['http' => ['method' => $method, 'header' => $headers, 'content' => $content, 'ignore_errors' => true, 'timeout' => 8]]);
    $body = @file_get_contents($GLOBALS['alerts_test_api_base_url'] . $path, false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $match) === 1) $status = (int) $match[1];
    $decoded = is_string($body) ? json_decode($body, true) : null;
    if ($status === 0 || !is_array($decoded)) throw new RuntimeException('Server dev tidak memberi JSON; pastikan ALERTS_TEST_API_BASE_URL aktif.');
    return [$status, $decoded];
}

function alerts_expect(bool $condition, string $label, int &$passes): void
{
    if (!$condition) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

try {
    [$status] = alerts_test_request('POST', '/api/admin/alerts.php', []);
    alerts_expect($status === 401, 'endpoint pengelolaan menolak tanpa autentikasi admin', $passes);
    [$status, $invalid] = alerts_test_request('POST', '/api/admin/alerts.php', ['title' => '', 'message' => '', 'source_name' => '', 'region_name' => null, 'station_id' => null, 'status' => 'published', 'is_active' => true], $token);
    alerts_expect($status === 422 && isset($invalid['errors']['title'], $invalid['errors']['message'], $invalid['errors']['source_name']), 'validasi judul, pesan, dan sumber dikembalikan pada field terkait', $passes);
    $payload = ['title' => 'DATA UJI peringatan manual', 'message' => 'DATA UJI informasi yang ditulis admin.', 'region_name' => 'DATA UJI wilayah sementara', 'station_id' => null, 'source_name' => 'DATA UJI sumber yang dicantumkan admin', 'status' => 'draft', 'is_active' => true];
    [$status, $created] = alerts_test_request('POST', '/api/admin/alerts.php', $payload, $token);
    if ($status !== 201 || !is_string($created['alert']['id'] ?? null)) throw new RuntimeException('Pembuatan draft DATA UJI gagal.');
    $id = $created['alert']['id'];
    alerts_expect(str_starts_with($id, 'alert-'), 'admin dapat menyimpan peringatan sebagai draft', $passes);
    [$status, $list] = alerts_test_request('GET', '/api/alerts.php');
    $contains = static fn(array $rows): bool => count(array_filter($rows, static fn(array $row): bool => ($row['id'] ?? null) === $id)) > 0;
    alerts_expect($status === 200 && !$contains($list['alerts'] ?? []), 'draft tidak terlihat pada daftar publik', $passes);
    [$status] = alerts_test_request('GET', '/api/alerts/detail.php?id=' . rawurlencode($id));
    alerts_expect($status === 404, 'detail draft tidak tersedia untuk publik', $passes);
    $payload['id'] = $id;
    $payload['title'] = 'DATA UJI peringatan diterbitkan';
    $payload['status'] = 'published';
    [$status, $updated] = alerts_test_request('POST', '/api/admin/alerts/update.php', $payload, $token);
    alerts_expect($status === 200 && ($updated['alert']['status'] ?? null) === 'published', 'admin dapat memperbarui dan menerbitkan peringatan', $passes);
    [$status, $list] = alerts_test_request('GET', '/api/alerts.php');
    alerts_expect($status === 200 && $contains($list['alerts'] ?? []), 'peringatan diterbitkan aktif tampil di daftar publik', $passes);
    [$status, $detail] = alerts_test_request('GET', '/api/alerts/detail.php?id=' . rawurlencode($id));
    alerts_expect($status === 200 && ($detail['alert']['source_name'] ?? null) === $payload['source_name'] && ($detail['alert']['region_name'] ?? null) === $payload['region_name'] && isset($detail['alert']['published_at'], $detail['alert']['updated_at']), 'detail publik mencantumkan sumber, wilayah, dan waktu WIB', $passes);
    $payload['title'] = 'DATA UJI peringatan diperbarui';
    $payload['message'] = 'DATA UJI pesan terbaru yang disimpan admin.';
    [$status] = alerts_test_request('POST', '/api/admin/alerts/update.php', $payload, $token);
    [$status, $detail] = alerts_test_request('GET', '/api/alerts/detail.php?id=' . rawurlencode($id));
    alerts_expect($status === 200 && ($detail['alert']['title'] ?? null) === $payload['title'] && ($detail['alert']['message'] ?? null) === $payload['message'], 'perubahan peringatan terbit oleh admin tampil pada API publik', $passes);
    $payload['is_active'] = false;
    [$status, $updated] = alerts_test_request('POST', '/api/admin/alerts/update.php', $payload, $token);
    alerts_expect($status === 200 && ($updated['alert']['is_active'] ?? true) === false, 'admin dapat menonaktifkan tanpa menghapus peringatan', $passes);
    [$status, $list] = alerts_test_request('GET', '/api/alerts.php');
    alerts_expect($status === 200 && !$contains($list['alerts'] ?? []), 'peringatan nonaktif tidak tampil di daftar publik', $passes);
    [$status] = alerts_test_request('GET', '/api/alerts/detail.php?id=' . rawurlencode($id));
    alerts_expect($status === 404, 'detail peringatan nonaktif tidak tersedia untuk publik', $passes);
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL);
    $exitCode = 1;
} finally {
    if ($id !== null) $pdo->prepare('DELETE FROM alert_announcements WHERE id = :id')->execute([':id' => $id]);
    $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash = :hash')->execute([':hash' => $tokenHash]);
}
if (isset($exitCode) && $exitCode !== 0) exit($exitCode);
fwrite(STDOUT, "Tes peringatan selesai: $passes pemeriksaan lulus. Data uji dan sesi sementara dibersihkan.\n");
