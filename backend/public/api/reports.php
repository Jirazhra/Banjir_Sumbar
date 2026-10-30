<?php
declare(strict_types=1);

require dirname(__DIR__) . '/_response.php';
require dirname(__DIR__, 2) . '/src/database.php';
require dirname(__DIR__, 2) . '/src/report_coordinates.php';

const MAX_REPORT_PHOTO_BYTES = 10 * 1024 * 1024;

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') {
    http_response_code(204);
    exit;
}

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'GET') {
    try {
        $pdo = database_connection();
        $statement = $pdo->query(
            "SELECT id, location, description, occurred_at, flood_depth_cm, latitude, longitude, status, created_at "
            . 'FROM reports ORDER BY created_at DESC, id DESC'
        );
        $jakarta = new DateTimeZone('Asia/Jakarta');
        $utc = new DateTimeZone('UTC');
        $reports = array_map(static function (array $row) use ($jakarta, $utc): array {
            $occurredAt = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['occurred_at'], $utc);
            $reportedAt = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['created_at'], $utc);
            if ($occurredAt === false || $reportedAt === false) {
                throw new RuntimeException('Invalid stored report timestamp.');
            }
            return [
                'id' => (string) $row['id'],
                'location' => (string) $row['location'],
                'description' => (string) $row['description'],
                'occurred_at' => $occurredAt->setTimezone($jakarta)->format('Y-m-d\\TH:i:sP'),
                'flood_depth_cm' => $row['flood_depth_cm'] === null ? null : (float) $row['flood_depth_cm'],
                'latitude' => $row['status'] === 'terverifikasi' && $row['latitude'] !== null ? (float) $row['latitude'] : null,
                'longitude' => $row['status'] === 'terverifikasi' && $row['longitude'] !== null ? (float) $row['longitude'] : null,
                'status' => (string) $row['status'],
                'reported_at' => $reportedAt->setTimezone($jakarta)->format('Y-m-d\\TH:i:sP'),
                'photo_url' => '/api/report-photo.php?id=' . rawurlencode((string) $row['id']),
            ];
        }, $statement->fetchAll());
        json_response(200, ['success' => true, 'reports' => $reports]);
    } catch (Throwable $error) {
        json_response(500, ['success' => false, 'message' => 'Daftar laporan sedang tidak tersedia.']);
    }
}

function report_validation_error(array $errors): never
{
    json_response(422, [
        'success' => false,
        'message' => 'Validasi laporan gagal.',
        'errors' => $errors,
    ]);
}

function ini_size_to_bytes(string $size): int
{
    $size = trim($size);
    if ($size === '') {
        return 0;
    }
    $unit = strtolower(substr($size, -1));
    $number = (float) $size;
    return (int) match ($unit) {
        'g' => $number * 1024 * 1024 * 1024,
        'm' => $number * 1024 * 1024,
        'k' => $number * 1024,
        default => $number,
    };
}

function parse_report_datetime(string $value): ?DateTimeImmutable
{
    $jakarta = new DateTimeZone('Asia/Jakarta');
    $utc = new DateTimeZone('UTC');
    $value = trim($value);
    $hasOffset = preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?(?:Z|[+-]\d{2}:\d{2})$/D', $value) === 1;
    $isLocal = preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?$/D', $value) === 1;
    if (!$hasOffset && !$isLocal) {
        return null;
    }

    $hasSeconds = preg_match('/T\d{2}:\d{2}:\d{2}/', $value) === 1;
    $format = $hasSeconds ? '!Y-m-d\TH:i:s' : '!Y-m-d\TH:i';
    if ($hasOffset) {
        $format .= 'P';
        if (str_ends_with($value, 'Z')) {
            $value = substr($value, 0, -1) . '+00:00';
        }
    }

    $parsed = DateTimeImmutable::createFromFormat($format, $value, $jakarta);
    $parseErrors = DateTimeImmutable::getLastErrors();
    if ($parsed === false || ($parseErrors !== false && ($parseErrors['warning_count'] > 0 || $parseErrors['error_count'] > 0))) {
        return null;
    }
    return $parsed->setTimezone($utc);
}

function valid_flood_depth(string $value): ?string
{
    $value = str_replace(',', '.', trim($value));
    if (strlen($value) > 128 || preg_match('/^\d+(?:\.\d+)?$/D', $value) !== 1) {
        return null;
    }
    [$integer, $fraction] = array_pad(explode('.', $value, 2), 2, '');
    $integer = ltrim($integer, '0');
    $fraction = rtrim($fraction, '0');
    if ($integer === '') {
        $integer = '0';
    }
    if (strlen($integer) > 14 || strlen($fraction) > 6) {
        return null; // Match the existing DECIMAL(20, 6) database column.
    }
    if (preg_match('/[1-9]/', $integer . $fraction) !== 1) {
        return null;
    }
    return $integer . ($fraction === '' ? '' : '.' . $fraction);
}

if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: GET, POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET atau POST.']);
}

$contentType = $_SERVER['CONTENT_TYPE'] ?? '';
if (preg_match('/^multipart\/form-data(?:;|$)/i', $contentType) !== 1) {
    json_response(415, ['success' => false, 'message' => 'Content-Type harus multipart/form-data.']);
}

$contentLength = (int) ($_SERVER['CONTENT_LENGTH'] ?? 0);
$postLimit = ini_size_to_bytes((string) ini_get('post_max_size'));
if ($postLimit > 0 && $contentLength > $postLimit) {
    json_response(413, ['success' => false, 'message' => 'Ukuran total permintaan melebihi batas server.']);
}

$errors = [];
$location = trim((string) ($_POST['location'] ?? ''));
$description = trim((string) ($_POST['description'] ?? ''));
$occurredInput = (string) ($_POST['occurred_at'] ?? '');

if (mb_strlen($location, 'UTF-8') < 3) {
    $errors['location'] = 'Lokasi wajib diisi minimal 3 karakter.';
} elseif (mb_strlen($location, 'UTF-8') > 255) {
    $errors['location'] = 'Lokasi maksimal 255 karakter.';
}
if (mb_strlen($description, 'UTF-8') < 10) {
    $errors['description'] = 'Deskripsi wajib diisi minimal 10 karakter.';
}
if ($occurredInput === '') {
    $errors['occurred_at'] = 'Waktu kejadian wajib diisi.';
} else {
    $occurredAt = parse_report_datetime($occurredInput);
    if ($occurredAt === null) {
        $errors['occurred_at'] = 'Gunakan format ISO 8601, misalnya 2026-10-26T10:30:00+07:00.';
    } elseif ($occurredAt > new DateTimeImmutable('now', new DateTimeZone('UTC'))) {
        $errors['occurred_at'] = 'Waktu kejadian tidak boleh melebihi waktu sekarang.';
    }
}

$floodDepth = null;
if (array_key_exists('flood_depth_cm', $_POST) && trim((string) $_POST['flood_depth_cm']) !== '') {
    $floodDepth = valid_flood_depth((string) $_POST['flood_depth_cm']);
    if ($floodDepth === null) {
        $errors['flood_depth_cm'] = 'Tinggi genangan harus berupa angka positif yang sesuai batas presisi database.';
    }
}
$coordinates = parse_report_coordinates($_POST);
$latitude = $coordinates['latitude'];
$longitude = $coordinates['longitude'];
$errors += $coordinates['errors'];
if (array_key_exists('status', $_POST)) {
    $errors['status'] = 'Status laporan ditentukan oleh server dan tidak boleh dikirim.';
}

$photo = $_FILES['photo'] ?? null;
if (!is_array($photo)) {
    $errors['photo'] = 'Foto kondisi genangan wajib dilampirkan.';
} elseif (($photo['error'] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
    $uploadError = (int) $photo['error'];
    $errors['photo'] = match ($uploadError) {
        UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE => 'Ukuran foto maksimal 10 MB.',
        UPLOAD_ERR_NO_FILE => 'Foto kondisi genangan wajib dilampirkan.',
        UPLOAD_ERR_PARTIAL => 'Unggahan foto tidak selesai. Silakan coba lagi.',
        default => 'Foto gagal diunggah. Silakan coba lagi.',
    };
} elseif (!isset($photo['tmp_name'], $photo['size']) || !is_uploaded_file($photo['tmp_name'])) {
    $errors['photo'] = 'File foto tidak dapat diverifikasi sebagai unggahan.';
} elseif ((int) $photo['size'] < 1) {
    $errors['photo'] = 'File foto kosong.';
} elseif ((int) $photo['size'] > MAX_REPORT_PHOTO_BYTES) {
    $errors['photo'] = 'Ukuran foto maksimal 10 MB.';
}

if ($errors !== []) {
    report_validation_error($errors);
}

if (!class_exists(finfo::class)) {
    json_response(500, [
        'success' => false,
        'message' => 'Validasi foto server tidak tersedia. Mulai ulang backend dengan ekstensi fileinfo aktif.',
    ]);
}

$finfo = new finfo(FILEINFO_MIME_TYPE);
$detectedMime = $finfo->file($photo['tmp_name']);
$allowedImages = [
    'image/jpeg' => 'jpg',
    'image/png' => 'png',
    'image/gif' => 'gif',
    'image/webp' => 'webp',
];
$imageInfo = @getimagesize($photo['tmp_name']);
if (!is_string($detectedMime) || !isset($allowedImages[$detectedMime]) || !is_array($imageInfo) || ($imageInfo['mime'] ?? '') !== $detectedMime) {
    report_validation_error(['photo' => 'File harus berisi gambar JPEG, PNG, GIF, atau WebP yang valid.']);
}

$extension = $allowedImages[$detectedMime];
$storageDirectory = dirname(__DIR__, 2) . '/storage/reports';
if (!is_dir($storageDirectory) && !mkdir($storageDirectory, 0750, true) && !is_dir($storageDirectory)) {
    json_response(500, ['success' => false, 'message' => 'Penyimpanan foto sedang tidak tersedia.']);
}

try {
    $id = 'report-' . bin2hex(random_bytes(16));
    $fileName = bin2hex(random_bytes(16)) . '.' . $extension;
    $absolutePhotoPath = $storageDirectory . '/' . $fileName;
    $relativePhotoPath = 'reports/' . $fileName;
    if (!move_uploaded_file($photo['tmp_name'], $absolutePhotoPath)) {
        json_response(500, ['success' => false, 'message' => 'Foto gagal disimpan. Silakan coba lagi.']);
    }

    $pdo = database_connection();
    $pdo->beginTransaction();
    $statement = $pdo->prepare(
        'INSERT INTO reports (id, location, description, occurred_at, flood_depth_cm, latitude, longitude, photo_path, photo_mime_type, photo_size_bytes, status) '
        . 'VALUES (:id, :location, :description, :occurred_at, :flood_depth_cm, :latitude, :longitude, :photo_path, :photo_mime_type, :photo_size_bytes, :status)'
    );
    $statement->execute([
        ':id' => $id,
        ':location' => $location,
        ':description' => $description,
        ':occurred_at' => $occurredAt->format('Y-m-d H:i:s'),
        ':flood_depth_cm' => $floodDepth,
        ':latitude' => $latitude,
        ':longitude' => $longitude,
        ':photo_path' => $relativePhotoPath,
        ':photo_mime_type' => $detectedMime,
        ':photo_size_bytes' => (int) $photo['size'],
        ':status' => 'menunggu',
    ]);
    $pdo->commit();

    json_response(201, [
        'success' => true,
        'report' => [
            'id' => $id,
            'status' => 'menunggu',
        ],
    ]);
} catch (Throwable $error) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) {
        $pdo->rollBack();
    }
    if (isset($absolutePhotoPath) && is_file($absolutePhotoPath)) {
        @unlink($absolutePhotoPath);
    }
    json_response(500, ['success' => false, 'message' => 'Laporan gagal disimpan. Silakan coba lagi.']);
}
