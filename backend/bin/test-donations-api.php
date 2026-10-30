<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$pdo = database_connection();
$GLOBALS['donation_test_api_base_url'] = rtrim((string) (getenv('DONATION_TEST_API_BASE_URL') ?: 'http://127.0.0.1:8001'), '/');
$GLOBALS['donation_test_host'] = 'donation-test-' . bin2hex(random_bytes(16)) . '.test';
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active=1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) {
    fwrite(STDERR, "Tes membutuhkan akun admin aktif.\n");
    exit(2);
}
$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 10 MINUTE))')
    ->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);
$suffix = bin2hex(random_bytes(8));
$campaignId = null;
$donationIds = [];
$createdAccount = false;
$passes = 0;
$exitCode = 0;
$runStarted = gmdate('Y-m-d H:i:s');
$config = $pdo->query('SELECT id FROM donation_payment_config WHERE id=1')->fetchColumn();
if ($config === false) {
    $pdo->prepare("INSERT INTO donation_payment_config (id,bank_name,account_name,account_number,instructions,updated_by_admin_id) VALUES (1,'DATA UJI','DATA UJI','0000000000','DATA UJI',(SELECT id FROM admins WHERE id=:admin))")
        ->execute([':admin' => (int) $adminId]);
    $createdAccount = true;
}

function donation_test_request(string $method, string $path, ?array $payload = null, ?string $token = null): array
{
    $headers = "Accept: application/json\r\nHost: " . $GLOBALS['donation_test_host'] . "\r\n";
    $body = '';
    if ($payload !== null) {
        $headers .= "Content-Type: application/json\r\n";
        $body = json_encode($payload, JSON_THROW_ON_ERROR);
    }
    if ($token !== null) $headers .= 'Authorization: Bearer ' . $token . "\r\n";
    $context = stream_context_create(['http' => ['method' => $method, 'header' => $headers, 'content' => $body, 'ignore_errors' => true, 'timeout' => 10]]);
    $response = @file_get_contents($GLOBALS['donation_test_api_base_url'] . $path, false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
    $json = is_string($response) ? json_decode($response, true) : null;
    if ($status === 0 || !is_array($json)) throw new RuntimeException('Server dev tidak merespons JSON; pastikan DONATION_TEST_API_BASE_URL aktif.');
    return [$status, $json];
}

function donation_test_submit(string $campaignId, string $suffix, string $png): array
{
    $boundary = 'DATAUJI' . bin2hex(random_bytes(12));
    $fields = ['campaign_id' => $campaignId, 'amount_rupiah' => '1234567', 'donor_name' => 'DATA UJI Donatur', 'donor_contact' => 'uji-' . $suffix . '@example.test', 'is_anonymous' => '0'];
    $body = '';
    foreach ($fields as $key => $value) $body .= "--$boundary\r\nContent-Disposition: form-data; name=\"$key\"\r\n\r\n$value\r\n";
    $body .= "--$boundary\r\nContent-Disposition: form-data; name=\"proof\"; filename=\"DATA-UJI.png\"\r\nContent-Type: image/png\r\n\r\n$png\r\n--$boundary--\r\n";
    $headers = "Accept: application/json\r\nHost: " . $GLOBALS['donation_test_host'] . "\r\nContent-Type: multipart/form-data; boundary=$boundary\r\n";
    $context = stream_context_create(['http' => ['method' => 'POST', 'header' => $headers, 'content' => $body, 'ignore_errors' => true, 'timeout' => 10]]);
    $response = @file_get_contents($GLOBALS['donation_test_api_base_url'] . '/api/donation-confirmations.php', false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
    $json = is_string($response) ? json_decode($response, true) : null;
    if ($status === 0 || !is_array($json)) throw new RuntimeException('Submit konfirmasi tidak mengembalikan JSON.');
    return [$status, $json];
}

function donation_test_image(string $path, ?string $token = null): array
{
    $headers = "Accept: image/*\r\nHost: " . $GLOBALS['donation_test_host'] . "\r\n" . ($token === null ? '' : "Authorization: Bearer $token\r\n");
    $context = stream_context_create(['http' => ['method' => 'GET', 'header' => $headers, 'ignore_errors' => true, 'timeout' => 10]]);
    $bytes = @file_get_contents($GLOBALS['donation_test_api_base_url'] . $path, false, $context);
    $status = 0;
    $mime = '';
    foreach (($http_response_header ?? []) as $header) {
        if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
        if (stripos($header, 'Content-Type:') === 0) $mime = trim(substr($header, strlen('Content-Type:')));
    }
    return [$status, $bytes, $mime];
}

function donation_test_expect(bool $ok, string $label, int &$passes): void
{
    if (!$ok) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

try {
    [$status] = donation_test_request('GET', '/api/admin/donations.php');
    donation_test_expect($status === 401, 'data konfirmasi admin mewajibkan Bearer admin', $passes);
    $payload = ['title' => 'DATA UJI Kampanye ' . $suffix, 'description' => 'Kampanye DATA UJI untuk tes integrasi API Donasi.', 'location' => 'DATA UJI', 'organizer' => 'DATA UJI', 'target_rupiah' => '9000000', 'starts_at' => '', 'ends_at' => '', 'image_url' => '', 'status' => 'draft'];
    [$status, $body] = donation_test_request('POST', '/api/admin/donation-campaigns.php', $payload, $token);
    if ($status !== 201 || !is_string($body['campaign']['id'] ?? null)) throw new RuntimeException('Pembuatan kampanye DATA UJI gagal.');
    $campaignId = $body['campaign']['id'];
    donation_test_expect(true, 'admin membuat kampanye DATA UJI', $passes);
    [$status, $body] = donation_test_request('GET', '/api/donation-campaigns.php');
    donation_test_expect($status === 200 && !in_array($campaignId, array_column($body['campaigns'] ?? [], 'id'), true), 'kampanye draft tidak dipublikasikan', $passes);
    $payload['id'] = $campaignId;
    $payload['status'] = 'published';
    [$status] = donation_test_request('POST', '/api/admin/donation-campaigns/update.php', $payload, $token);
    donation_test_expect($status === 200, 'admin menerbitkan kampanye DATA UJI', $passes);
    [$status, $body] = donation_test_request('GET', '/api/donation-campaigns.php');
    donation_test_expect($status === 200 && count(array_filter($body['campaigns'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $campaignId && ($r['total_verified_rupiah'] ?? null) === 0)) === 1, 'daftar publik menampilkan kampanye dengan total awal nol', $passes);
    [$status, $detail] = donation_test_request('GET', '/api/donation-campaigns/detail.php?id=' . rawurlencode($campaignId));
    $account = $detail['payment_account'] ?? null;
    $accountValid = is_array($account)
        && is_string($account['bank_name'] ?? null)
        && is_string($account['account_name'] ?? null)
        && is_string($account['account_number'] ?? null);
    donation_test_expect($status === 200 && $accountValid, 'detail kampanye mengirim rekening yang dikonfigurasi', $passes);

    $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/ocAAAAAASUVORK5CYII=', true);
    if (!is_string($png) || @getimagesizefromstring($png) === false) throw new RuntimeException('Fixture PNG DATA UJI tidak valid.');
    [$status, $body] = donation_test_submit($campaignId, $suffix, $png);
    if ($status !== 201 || !is_string($body['donation']['id'] ?? null)) throw new RuntimeException('Submit donasi DATA UJI gagal.');
    $donationIds[] = $body['donation']['id'];
    donation_test_expect(($body['donation']['status'] ?? null) === 'pending', 'konfirmasi baru berstatus Menunggu Verifikasi', $passes);
    donation_test_expect(!isset($body['donation']['donor_name'], $body['donation']['proof_url']), 'respons publik tidak mengirim PII atau URL bukti', $passes);
    [$status, $public] = donation_test_request('GET', '/api/donation-campaigns.php');
    $publicCampaign = array_values(array_filter($public['campaigns'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $campaignId))[0] ?? [];
    donation_test_expect($status === 200 && ($publicCampaign['total_verified_rupiah'] ?? null) === 0, 'donasi pending belum dihitung pada total terkumpul', $passes);
    [$status, $adminRows] = donation_test_request('GET', '/api/admin/donations.php', null, $token);
    $row = array_values(array_filter($adminRows['donations'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $donationIds[0]))[0] ?? [];
    donation_test_expect($status === 200 && ($row['donor_name'] ?? null) === 'DATA UJI Donatur', 'PII konfirmasi hanya tersedia di daftar admin terautentikasi', $passes);
    [$proofStatus] = donation_test_image((string) ($row['proof_url'] ?? ''));
    donation_test_expect($proofStatus === 401, 'bukti transfer ditolak tanpa autentikasi admin', $passes);
    [$proofStatus, $proofBytes, $proofMime] = donation_test_image((string) ($row['proof_url'] ?? ''), $token);
    donation_test_expect($proofStatus === 200 && $proofMime === 'image/png' && is_string($proofBytes) && hash_equals($png, $proofBytes), 'admin dapat membaca byte bukti transfer dengan MIME yang benar', $passes);
    [$status] = donation_test_request('POST', '/api/admin/donations/review.php', ['id' => $donationIds[0], 'action' => 'verify'], $token);
    donation_test_expect($status === 200, 'admin dapat memverifikasi konfirmasi pending', $passes);
    [$status] = donation_test_request('POST', '/api/admin/donations/review.php', ['id' => $donationIds[0], 'action' => 'reject', 'reason' => 'DATA UJI'], $token);
    donation_test_expect($status === 409, 'konfirmasi final tidak dapat diproses dua kali', $passes);
    [$status, $public] = donation_test_request('GET', '/api/donation-campaigns.php');
    $publicCampaign = array_values(array_filter($public['campaigns'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $campaignId))[0] ?? [];
    donation_test_expect($status === 200 && ($publicCampaign['total_verified_rupiah'] ?? null) === 1234567, 'total kampanye menghitung nominal terverifikasi tepat satu kali', $passes);
    [$status, $body] = donation_test_submit($campaignId, $suffix, $png);
    if ($status !== 201 || !is_string($body['donation']['id'] ?? null)) throw new RuntimeException('Konfirmasi kedua DATA UJI gagal.');
    $donationIds[] = $body['donation']['id'];
    [$status] = donation_test_request('POST', '/api/admin/donations/review.php', ['id' => $donationIds[1], 'action' => 'reject', 'reason' => 'DATA UJI: bukti tidak cocok.'], $token);
    donation_test_expect($status === 200, 'admin dapat menolak konfirmasi pending dengan alasan', $passes);
    [$status, $adminRows] = donation_test_request('GET', '/api/admin/donations.php', null, $token);
    $rejected = array_values(array_filter($adminRows['donations'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $donationIds[1]))[0] ?? [];
    donation_test_expect($status === 200 && ($rejected['status'] ?? null) === 'rejected' && count($rejected['history'] ?? []) === 1, 'penolakan tersimpan di riwayat pemrosesan', $passes);
    [$status, $public] = donation_test_request('GET', '/api/donation-campaigns.php');
    $publicCampaign = array_values(array_filter($public['campaigns'] ?? [], static fn(array $r): bool => ($r['id'] ?? null) === $campaignId))[0] ?? [];
    donation_test_expect($status === 200 && ($publicCampaign['total_verified_rupiah'] ?? null) === 1234567, 'konfirmasi ditolak tidak menambah total terkumpul', $passes);
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL);
    $exitCode = 1;
} finally {
    if ($campaignId !== null) {
        foreach ($donationIds as $id) {
            $pdo->prepare('DELETE FROM donation_processing_history WHERE donation_id=:id')->execute([':id' => $id]);
            $q = $pdo->prepare('SELECT proof_path FROM donation_confirmations WHERE id=:id');
            $q->execute([':id' => $id]);
            $proof = $q->fetchColumn();
            if (is_string($proof) && preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D', $proof) === 1) @unlink(dirname(__DIR__) . '/storage/donations/proofs/' . $proof);
            $pdo->prepare('DELETE FROM donation_confirmations WHERE id=:id')->execute([':id' => $id]);
        }
        $pdo->prepare('DELETE FROM donation_campaigns WHERE id=:id')->execute([':id' => $campaignId]);
    }
    if ($createdAccount) $pdo->exec('DELETE FROM donation_payment_config WHERE id=1');
    $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash=:hash')->execute([':hash' => $tokenHash]);
    $key = (require dirname(__DIR__) . '/config/config.local.php')['volunteer_encryption_key'] ?? '';
    if (is_string($key) && preg_match('/^[a-f0-9]{64}$/D', $key) === 1) {
        $ipHash = hash_hmac('sha256', '127.0.0.1|' . $GLOBALS['donation_test_host'], hex2bin($key));
        $q = $pdo->prepare('DELETE FROM donation_submission_limits WHERE ip_hash=:hash AND attempted_at>=:started');
        $q->execute([':hash' => $ipHash, ':started' => $runStarted]);
    }
}
if ($exitCode !== 0) exit($exitCode);
fwrite(STDOUT, "Tes API Donasi selesai: $passes pemeriksaan lulus. Record DATA UJI dan sesi sementara dibersihkan.\n");
