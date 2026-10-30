<?php
declare(strict_types=1);

require_once __DIR__ . '/admin_auth.php';

function news_error(int $status, string $message, array $errors = []): never
{
    $payload = ['success' => false, 'message' => $message];
    if ($errors !== []) $payload['errors'] = $errors;
    json_response($status, $payload);
}

function news_read_json(): array
{
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 6 * 1024 * 1024) news_error(413, 'Ukuran permintaan terlalu besar.');
    if (str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'multipart/form-data')) return $_POST;
    if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
        news_error(415, 'Content-Type harus application/json.');
    }
    $payload = json_decode((string) file_get_contents('php://input'), true);
    if (!is_array($payload)) news_error(400, 'JSON permintaan tidak valid.');
    return $payload;
}

function news_text(array $payload, string $key, int $max, array &$errors): ?string
{
    $value = $payload[$key] ?? null;
    if (!is_string($value) || trim($value) === '') {
        $errors[$key] = 'Field wajib diisi.';
        return null;
    }
    $value = trim($value);
    if (mb_strlen($value, 'UTF-8') > $max) {
        $errors[$key] = 'Maksimal ' . $max . ' karakter.';
        return null;
    }
    return $value;
}

function news_http_url(array $payload, string $key, array &$errors): ?string
{
    $value = news_text($payload, $key, 2048, $errors);
    if ($value === null) return null;
    $parts = parse_url($value);
    if (filter_var($value, FILTER_VALIDATE_URL) === false || !is_array($parts) ||
        !in_array(strtolower((string) ($parts['scheme'] ?? '')), ['http', 'https'], true) ||
        trim((string) ($parts['host'] ?? '')) === '' || isset($parts['user']) || isset($parts['pass']) ||
        (isset($parts['port']) && ($parts['port'] < 1 || $parts['port'] > 65535))) {
        $errors[$key] = 'URL harus valid dan menggunakan http atau https.';
        return null;
    }
    return $value;
}

/** @return array{errors: array<string,string>, values: array<string,mixed>} */
function news_validate(array $payload, bool $hasUpload = false, bool $imageOptional = false): array
{
    $allowed = ['id', 'title', 'summary', 'image_url', 'source_name', 'article_url', 'status'];
    $errors = [];
    foreach (array_diff(array_keys($payload), $allowed) as $unknown) {
        $errors[(string) $unknown] = 'Field ini tidak dikenal atau ditentukan server.';
    }
    $title = news_text($payload, 'title', 180, $errors);
    $summary = news_text($payload, 'summary', 600, $errors);
    $imageUrl = null;
    if (!$hasUpload && !($imageOptional && trim((string) ($payload['image_url'] ?? '')) === '')) {
        $imageUrl = news_http_url($payload, 'image_url', $errors);
    } elseif (trim((string) ($payload['image_url'] ?? '')) !== '') {
        $imageUrl = news_http_url($payload, 'image_url', $errors);
    }
    $sourceName = news_text($payload, 'source_name', 120, $errors);
    $articleUrl = news_http_url($payload, 'article_url', $errors);
    $status = $payload['status'] ?? null;
    if (!is_string($status) || !in_array($status, ['draft', 'published'], true)) {
        $errors['status'] = 'Status harus draft atau published.';
    }
    return [
        'errors' => $errors,
        'values' => [
            'title' => $title,
            'summary' => $summary,
            'image_url' => $imageUrl,
            'source_name' => $sourceName,
            'article_url' => $articleUrl,
            'status' => $status,
        ],
    ];
}

function news_store_upload(): ?array
{
    $file = $_FILES['image'] ?? null;
    if (!is_array($file) || ($file['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) return null;
    if (($file['error'] ?? UPLOAD_ERR_OK) !== UPLOAD_ERR_OK || !is_uploaded_file((string) ($file['tmp_name'] ?? '')) || (int) ($file['size'] ?? 0) > 5 * 1024 * 1024) {
        news_error(422, 'Gambar gagal diunggah.', ['image' => 'Gunakan gambar maksimal 5 MB.']);
    }
    $tmp = (string) $file['tmp_name'];
    $mime = (new finfo(FILEINFO_MIME_TYPE))->file($tmp);
    $extensions = ['image/jpeg' => 'jpg', 'image/png' => 'png', 'image/webp' => 'webp'];
    if (!is_string($mime) || !isset($extensions[$mime]) || @getimagesize($tmp) === false) {
        news_error(422, 'Format gambar tidak didukung.', ['image' => 'Pilih gambar JPEG, PNG, atau WebP yang valid.']);
    }
    $directory = dirname(__DIR__) . '/storage/news';
    if (!is_dir($directory) && !mkdir($directory, 0750, true) && !is_dir($directory)) throw new RuntimeException('News storage unavailable.');
    $name = bin2hex(random_bytes(24)) . '.' . $extensions[$mime];
    if (!move_uploaded_file($tmp, $directory . '/' . $name)) throw new RuntimeException('News image could not be stored.');
    return ['path' => $name, 'mime' => $mime, 'size' => (int) $file['size']];
}

function news_payload(array $row): array
{
    $publishedAt = null;
    if ($row['published_at'] !== null) {
        $date = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['published_at'], new DateTimeZone('UTC'));
        $publishedAt = $date === false ? null : $date->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d\TH:i:sP');
    }
    return [
        'id' => (string) $row['id'],
        'title' => (string) $row['title'],
        'summary' => (string) $row['summary'],
        'image_url' => $row['uploaded_image_path'] !== null
            ? '/api/news-image.php?id=' . rawurlencode((string) $row['id'])
            : (string) $row['image_url'],
        'source_name' => (string) $row['source_name'],
        'article_url' => (string) $row['article_url'],
        'status' => (string) $row['status'],
        'published_at' => $publishedAt,
    ];
}

function news_log_failure(string $operation, Throwable $error): void
{
    error_log(sprintf('[news.%s] %s: %s at %s:%d', $operation, get_class($error), $error->getMessage(), $error->getFile(), $error->getLine()));
}
