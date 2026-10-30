<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
$pdo = database_connection();
$GLOBALS['news_test_api_base_url'] = rtrim((string) (getenv('NEWS_TEST_API_BASE_URL') ?: 'http://127.0.0.1:8001'), '/');
$adminId = $pdo->query('SELECT id FROM admins WHERE is_active = 1 ORDER BY id LIMIT 1')->fetchColumn();
if ($adminId === false) { fwrite(STDERR, "Tes membutuhkan akun admin aktif.\n"); exit(2); }
$token = bin2hex(random_bytes(32));
$tokenHash = hash('sha256', $token);
$pdo->prepare('INSERT INTO admin_sessions (token_hash,admin_id,expires_at) VALUES (:hash,:admin,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 5 MINUTE))')->execute([':hash' => $tokenHash, ':admin' => (int) $adminId]);
$suffix = strtoupper(bin2hex(random_bytes(4)));
$title = 'DATA UJI Berita ' . $suffix;
$articleUrl = 'https://source.example.test/data-uji-' . strtolower($suffix);
$createdId = null;
$uploadedId = null;
$passes = 0;
$exitCode = 0;
function news_test_request(string $method, string $path, ?array $payload = null, ?string $token = null): array {
    $headers = "Accept: application/json\r\n";
    $body = '';
    if ($payload !== null) { $headers .= "Content-Type: application/json\r\n"; $body = json_encode($payload, JSON_THROW_ON_ERROR); }
    if ($token !== null) $headers .= 'Authorization: Bearer ' . $token . "\r\n";
    $context = stream_context_create(['http' => ['method' => $method, 'header' => $headers, 'content' => $body, 'ignore_errors' => true, 'timeout' => 8]]);
    $response = @file_get_contents($GLOBALS['news_test_api_base_url'] . $path, false, $context);
    $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
    $json = is_string($response) ? json_decode($response, true) : null;
    if ($status === 0 || !is_array($json)) throw new RuntimeException('Server dev tidak merespons JSON; pastikan NEWS_TEST_API_BASE_URL aktif.');
    return [$status, $json];
}
function news_test_upload(array $payload, string $token, string $bytes): array {
    $boundary = 'DATAUJI' . bin2hex(random_bytes(12)); $body = '';
    foreach ($payload as $key => $value) $body .= "--$boundary\r\nContent-Disposition: form-data; name=\"$key\"\r\n\r\n$value\r\n";
    $body .= "--$boundary\r\nContent-Disposition: form-data; name=\"image\"; filename=\"DATA-UJI.png\"\r\nContent-Type: image/png\r\n\r\n$bytes\r\n--$boundary--\r\n";
    $headers = "Accept: application/json\r\nContent-Type: multipart/form-data; boundary=$boundary\r\nAuthorization: Bearer $token\r\n";
    $context = stream_context_create(['http' => ['method' => 'POST', 'header' => $headers, 'content' => $body, 'ignore_errors' => true, 'timeout' => 8]]);
    $response = @file_get_contents($GLOBALS['news_test_api_base_url'] . '/api/admin/news.php', false, $context); $status = 0;
    foreach (($http_response_header ?? []) as $header) if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
    $json = is_string($response) ? json_decode($response, true) : null;
    if ($status === 0 || !is_array($json)) throw new RuntimeException('Upload test did not return JSON.');
    return [$status, $json];
}
function news_test_image(string $path, ?string $token = null): array {
    $headers = "Accept: image/*\r\n" . ($token === null ? '' : "Authorization: Bearer $token\r\n");
    $context = stream_context_create(['http' => ['method' => 'GET', 'header' => $headers, 'ignore_errors' => true, 'timeout' => 8]]);
    $bytes = @file_get_contents($GLOBALS['news_test_api_base_url'] . $path, false, $context); $status = 0; $mime = '';
    foreach (($http_response_header ?? []) as $header) {
        if (preg_match('/^HTTP\/\S+\s+(\d+)/', $header, $m) === 1) $status = (int) $m[1];
        if (stripos($header, 'Content-Type:') === 0) $mime = trim(substr($header, strlen('Content-Type:')));
    }
    return [$status, $bytes, $mime];
}
function news_expect(bool $ok, string $label, int &$passes): void { if (!$ok) throw new RuntimeException('Gagal: ' . $label); ++$passes; fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL); }
$payload = ['title' => $title, 'summary' => 'Ringkasan pendek DATA UJI; bukan artikel atau informasi resmi.', 'image_url' => 'https://source.example.test/data-uji-image.png', 'source_name' => 'DATA UJI', 'article_url' => $articleUrl, 'status' => 'draft'];
try {
    [$status] = news_test_request('POST', '/api/admin/news.php', $payload);
    news_expect($status === 401, 'endpoint admin mewajibkan sesi bearer', $passes);
    $invalid = $payload; $invalid['article_url'] = 'ftp://source.example.test/not-http';
    [$status, $body] = news_test_request('POST', '/api/admin/news.php', $invalid, $token);
    news_expect($status === 422 && isset($body['errors']['article_url']), 'URL artikel selain HTTP/HTTPS ditolak dengan rincian field', $passes);
    [$status, $body] = news_test_request('POST', '/api/admin/news.php', $payload, $token);
    if ($status !== 201 || !is_string($body['news']['id'] ?? null)) throw new RuntimeException('Simpan draft DATA UJI gagal, HTTP ' . $status . ': ' . ($body['message'] ?? 'respons tidak valid'));
    $createdId = $body['news']['id'];
    news_expect(true, 'berita DATA UJI tersimpan sebagai draft', $passes);
    [$status, $body] = news_test_request('GET', '/api/news.php');
    news_expect($status === 200 && count(array_filter($body['news'] ?? [], static fn(array $item): bool => ($item['id'] ?? null) === $createdId)) === 0, 'berita draft tidak tampil pada API publik', $passes);
    [$status, $body] = news_test_request('GET', '/api/admin/news.php', null, $token);
    $draft = array_values(array_filter($body['news'] ?? [], static fn(array $item): bool => ($item['id'] ?? null) === $createdId));
    news_expect($status === 200 && count($draft) === 1 && ($draft[0]['status'] ?? null) === 'draft', 'admin dapat membaca draft beserta metadata sumbernya', $passes);
    $payload['id'] = $createdId; $payload['status'] = 'published';
    [$status] = news_test_request('POST', '/api/admin/news/update.php', $payload, $token);
    news_expect($status === 200, 'berita dapat diubah dari draft menjadi terbit', $passes);
    [$status, $body] = news_test_request('GET', '/api/news.php');
    $published = array_values(array_filter($body['news'] ?? [], static fn(array $item): bool => ($item['id'] ?? null) === $createdId));
    news_expect($status === 200 && count($published) === 1 && ($published[0]['article_url'] ?? null) === $articleUrl && ($published[0]['source_name'] ?? null) === 'DATA UJI', 'API publik hanya mengirim berita terbit dan URL asli yang dimasukkan admin', $passes);
    $payload['title'] = 'DATA UJI Berita Diperbarui ' . $suffix;
    $payload['summary'] = 'Ringkasan DATA UJI yang telah diperbarui admin.';
    [$status] = news_test_request('POST', '/api/admin/news/update.php', $payload, $token);
    [$status, $body] = news_test_request('GET', '/api/news.php');
    $updated = array_values(array_filter($body['news'] ?? [], static fn(array $item): bool => ($item['id'] ?? null) === $createdId));
    news_expect($status === 200 && count($updated) === 1 && ($updated[0]['title'] ?? null) === $payload['title'] && ($updated[0]['summary'] ?? null) === $payload['summary'], 'perubahan berita terbit oleh admin tampil pada API publik', $passes);
    $png = base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAAAAAA6fptVAAAACklEQVR4nGNgAAAAAgABSK+kcQAAAABJRU5ErkJggg==', true);
    if (!is_string($png)) throw new RuntimeException('Invalid DATA UJI PNG.');
    $uploadPayload = ['title' => 'DATA UJI Upload ' . $suffix, 'summary' => 'Ringkasan DATA UJI', 'image_url' => '', 'source_name' => 'DATA UJI', 'article_url' => $articleUrl, 'status' => 'draft'];
    [$status, $body] = news_test_upload($uploadPayload, $token, $png);
    if ($status !== 201 || !is_string($body['news']['id'] ?? null)) throw new RuntimeException('Upload failed HTTP ' . $status . ': ' . ($body['message'] ?? 'invalid response'));
    $uploadedId = $body['news']['id'];
    [$status, $body] = news_test_request('GET', '/api/admin/news.php', null, $token);
    $uploaded = array_values(array_filter($body['news'] ?? [], static fn(array $item): bool => ($item['id'] ?? null) === $uploadedId));
    $imagePath = (string)($uploaded[0]['image_url'] ?? '');
    news_expect($status === 200 && count($uploaded) === 1 && str_starts_with($imagePath, '/api/news-image.php?id=') && ($uploaded[0]['status'] ?? null) === 'draft', 'unggahan gambar DATA UJI disimpan, dipetakan ke endpoint privat, dan tetap draft', $passes);
    [$imageStatus] = news_test_image($imagePath);
    news_expect($imageStatus === 401, 'gambar berita draft tidak dapat diakses tanpa sesi admin', $passes);
    [$imageStatus, $imageBytes, $imageMime] = news_test_image($imagePath, $token);
    news_expect($imageStatus === 200 && $imageMime === 'image/png' && is_string($imageBytes) && hash_equals($png, $imageBytes), 'endpoint mengirim byte PNG unggahan dengan tipe konten yang benar kepada admin', $passes);
} catch (Throwable $error) { fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL); $exitCode = 1; }
finally {
    $find = $pdo->prepare('SELECT id,uploaded_image_path FROM news_articles WHERE (title=:title OR title=:upload_title) AND source_name=:source AND created_by_admin_id=:admin');
    $find->execute([':title' => $title, ':upload_title' => 'DATA UJI Upload ' . $suffix, ':source' => 'DATA UJI', ':admin' => (int) $adminId]);
    foreach ($find->fetchAll() as $row) {
        if (is_string($row['uploaded_image_path']) && preg_match('/^[a-f0-9]{48}\.(jpg|png|webp)$/D', $row['uploaded_image_path'])) @unlink(dirname(__DIR__) . '/storage/news/' . $row['uploaded_image_path']);
        $pdo->prepare('DELETE FROM news_articles WHERE id=:id')->execute([':id' => $row['id']]);
    }
    $pdo->prepare('DELETE FROM admin_sessions WHERE token_hash=:hash')->execute([':hash' => $tokenHash]);
}
if ($exitCode !== 0) exit($exitCode);
fwrite(STDOUT, "Tes API berita selesai: $passes pemeriksaan lulus. Hanya record DATA UJI dan sesi sementara dibersihkan.\n");
