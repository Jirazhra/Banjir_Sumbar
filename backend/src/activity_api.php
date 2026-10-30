<?php
declare(strict_types=1);
require_once __DIR__ . '/admin_auth.php';

function activity_error(int $status, string $message, array $errors = []): never {
    $payload = ['success' => false, 'message' => $message];
    if ($errors !== []) $payload['errors'] = $errors;
    json_response($status, $payload);
}

function activity_payload_input(): array {
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 6 * 1024 * 1024) activity_error(413, 'Ukuran permintaan terlalu besar.');
    if (str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'multipart/form-data')) return $_POST;
    if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) activity_error(415, 'Content-Type harus application/json atau multipart/form-data.');
    $data = json_decode((string) file_get_contents('php://input'), true);
    if (!is_array($data)) activity_error(400, 'JSON permintaan tidak valid.');
    return $data;
}

function activity_validate(array $p): array {
    $allowed = ['id','volunteer_program_id','title','summary','content','location','event_date','image_url','source_name','organizer','status'];
    $errors = [];
    foreach (array_diff(array_keys($p), $allowed) as $key) $errors[(string) $key] = 'Field ini tidak dikenal atau ditentukan server.';
    $text = static function(string $key, int $max, bool $optional = false) use ($p, &$errors): ?string {
        $value = $p[$key] ?? '';
        if (!is_string($value)) { $errors[$key] = 'Format teks tidak valid.'; return null; }
        $value = trim($value);
        if ($value === '' && $optional) return null;
        if ($value === '') { $errors[$key] = 'Field wajib diisi.'; return null; }
        if (mb_strlen($value, 'UTF-8') > $max) { $errors[$key] = 'Maksimal ' . $max . ' karakter.'; return null; }
        return $value;
    };
    $title = $text('title', 180); $summary = $text('summary', 600); $content = $text('content', 60000);
    $location = $text('location', 240); $source = $text('source_name', 180); $organizer = $text('organizer', 180, true);
    $program = $text('volunteer_program_id', 64, true);
    if ($program !== null && preg_match('/^volunteer-[a-f0-9]{24}$/D', $program) !== 1) $errors['volunteer_program_id'] = 'Pilih program Volunteer yang valid.';
    $dateRaw = $text('event_date', 32); $date = null;
    if ($dateRaw !== null) {
        try {
            if (preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}(?::\d{2})?(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/D', $dateRaw) !== 1) throw new InvalidArgumentException('ISO-8601 offset required.');
            $parsed = new DateTimeImmutable($dateRaw);
            $date = $parsed->setTimezone(new DateTimeZone('UTC'))->format('Y-m-d H:i:s');
        }
        catch (Throwable) { $errors['event_date'] = 'Tanggal dan waktu kegiatan tidak valid.'; }
    }
    $image = $text('image_url', 2048, true);
    if ($image !== null) {
        $parts = parse_url($image);
        if (filter_var($image, FILTER_VALIDATE_URL) === false || !is_array($parts) || !in_array(strtolower((string) ($parts['scheme'] ?? '')), ['http','https'], true) || trim((string) ($parts['host'] ?? '')) === '' || isset($parts['user']) || isset($parts['pass'])) $errors['image_url'] = 'URL gambar harus valid dengan http atau https.';
    }
    $status = $p['status'] ?? null;
    if (!is_string($status) || !in_array($status, ['draft','published'], true)) $errors['status'] = 'Status harus draft atau published.';
    return ['errors'=>$errors,'values'=>['volunteer_program_id'=>$program,'title'=>$title,'summary'=>$summary,'content'=>$content,'location'=>$location,'event_date'=>$date,'image_url'=>$image,'source_name'=>$source,'organizer'=>$organizer,'status'=>$status]];
}

function activity_store_image(): ?array {
    $f = $_FILES['image'] ?? null;
    if (!is_array($f) || ($f['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) return null;
    if (($f['error'] ?? UPLOAD_ERR_OK) !== UPLOAD_ERR_OK || !is_uploaded_file((string) ($f['tmp_name'] ?? '')) || (int) ($f['size'] ?? 0) > 5 * 1024 * 1024) activity_error(422, 'Gambar gagal diunggah.', ['image'=>'Pilih gambar maksimal 5 MB.']);
    $tmp = (string) $f['tmp_name']; $mime = (new finfo(FILEINFO_MIME_TYPE))->file($tmp); $ext = ['image/jpeg'=>'jpg','image/png'=>'png','image/webp'=>'webp'];
    if (!is_string($mime) || !isset($ext[$mime]) || @getimagesize($tmp) === false) activity_error(422, 'Format gambar tidak didukung.', ['image'=>'Pilih gambar JPEG, PNG, atau WebP yang valid.']);
    $dir = dirname(__DIR__) . '/storage/activities'; if (!is_dir($dir) && !mkdir($dir, 0750, true) && !is_dir($dir)) throw new RuntimeException('Activity image storage unavailable.');
    $name = bin2hex(random_bytes(24)) . '.' . $ext[$mime]; if (!move_uploaded_file($tmp, $dir . '/' . $name)) throw new RuntimeException('Activity image could not be stored.');
    return ['path'=>$name,'mime'=>$mime,'size'=>(int)$f['size']];
}

function activity_item(array $r): array {
    $date = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string)$r['event_date'], new DateTimeZone('UTC'));
    return ['id'=>(string)$r['id'],'volunteer_program_id'=>$r['volunteer_program_id']===null?null:(string)$r['volunteer_program_id'],'title'=>(string)$r['title'],'summary'=>(string)$r['summary'],'content'=>(string)$r['content'],'location'=>(string)$r['location'],'event_date'=>$date===false?(string)$r['event_date']:$date->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d\TH:i:sP'),'image_url'=>$r['uploaded_image_path']!==null?'/api/activity-image.php?id='.rawurlencode((string)$r['id']):$r['image_url'],'source_name'=>(string)$r['source_name'],'organizer'=>(string)($r['organizer']??''),'status'=>(string)$r['status'],'published_at'=>$r['published_at']];
}

function activity_log(string $op, Throwable $e): void { error_log(sprintf('[activity.%s] %s: %s at %s:%d',$op,get_class($e),$e->getMessage(),$e->getFile(),$e->getLine())); }
