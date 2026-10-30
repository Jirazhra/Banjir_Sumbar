<?php
declare(strict_types=1);

require_once __DIR__ . '/admin_auth.php';

function evacuation_error(int $status, string $message, array $errors = []): never
{
    $payload = ['success' => false, 'message' => $message];
    if ($errors !== []) $payload['errors'] = $errors;
    json_response($status, $payload);
}

function evacuation_log_failure(string $operation, Throwable $error): void
{
    // Keep database diagnostics in the PHP server log; never return exception details to clients.
    error_log(sprintf(
        '[evacuation.%s] %s: %s at %s:%d',
        $operation,
        get_class($error),
        $error->getMessage(),
        $error->getFile(),
        $error->getLine(),
    ));
}

function evacuation_read_json(): array
{
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 32768) evacuation_error(413, 'Ukuran permintaan terlalu besar.');
    if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
        evacuation_error(415, 'Content-Type harus application/json.');
    }
    $payload = json_decode((string) file_get_contents('php://input'), true);
    if (!is_array($payload)) evacuation_error(400, 'JSON permintaan tidak valid.');
    return $payload;
}

function evacuation_nullable_text(array $payload, string $key, int $max, array &$errors, bool $required = false): ?string
{
    $value = $payload[$key] ?? null;
    if ($value === null || (is_string($value) && trim($value) === '')) {
        if ($required) $errors[$key] = 'Field wajib diisi (maksimal ' . $max . ' karakter).';
        return null;
    }
    if (!is_string($value)) {
        $errors[$key] = 'Field harus berupa teks (maksimal ' . $max . ' karakter).';
        return null;
    }
    $value = trim($value);
    if (mb_strlen($value, 'UTF-8') > $max) {
        $errors[$key] = 'Field maksimal ' . $max . ' karakter.';
        return null;
    }
    return $value;
}

/** @return array{errors: array<string,string>, values: array<string,mixed>} */
function evacuation_validate_location(array $payload): array
{
    $allowed = [
        'id', 'name', 'location_type', 'address', 'area', 'subdistrict', 'latitude', 'longitude',
        'facilities', 'capacity', 'contact', 'operating_hours', 'operational_status', 'source_name', 'is_active',
    ];
    $errors = [];
    foreach (array_diff(array_keys($payload), $allowed) as $unknown) {
        $errors[(string) $unknown] = 'Field ini tidak dikenal atau ditentukan server.';
    }
    $name = evacuation_nullable_text($payload, 'name', 160, $errors, true);
    $area = evacuation_nullable_text($payload, 'area', 160, $errors, true);
    $locationType = $payload['location_type'] ?? null;
    $address = evacuation_nullable_text($payload, 'address', 255, $errors);
    $subdistrict = evacuation_nullable_text($payload, 'subdistrict', 160, $errors);
    $contact = evacuation_nullable_text($payload, 'contact', 100, $errors);
    $operatingHours = evacuation_nullable_text($payload, 'operating_hours', 160, $errors);
    $operationalStatus = evacuation_nullable_text($payload, 'operational_status', 100, $errors);
    $source = evacuation_nullable_text($payload, 'source_name', 200, $errors);

    if ($name === null) $errors['name'] = 'Nama lokasi wajib diisi (maksimal 160 karakter).';
    if ($area === null) $errors['area'] = 'Kota/kabupaten wajib diisi (maksimal 160 karakter).';
    if (!is_string($locationType) || !in_array($locationType, ['evacuation_point', 'post'], true)) {
        $errors['location_type'] = 'Jenis lokasi harus evacuation_point atau post.';
    }

    $coordinates = [];
    foreach (['latitude' => [-90, 90], 'longitude' => [-180, 180]] as $key => [$min, $max]) {
        $value = $payload[$key] ?? null;
        if ((!is_int($value) && !is_float($value) && !is_string($value)) ||
            !is_numeric($value) || !is_finite((float) $value) || (float) $value < $min || (float) $value > $max) {
            $errors[$key] = $key === 'latitude'
                ? 'Lintang harus berupa angka antara -90 dan 90.'
                : 'Bujur harus berupa angka antara -180 dan 180.';
        } else {
            $coordinates[$key] = number_format((float) $value, 7, '.', '');
        }
    }

    $facilities = $payload['facilities'] ?? null;
    if ($facilities !== null) {
        if (!is_array($facilities) || count($facilities) > 30) {
            $errors['facilities'] = 'Fasilitas harus berupa daftar maksimal 30 item.';
        } else {
            $cleanFacilities = [];
            foreach ($facilities as $index => $facility) {
                if (!is_string($facility) || trim($facility) === '' || mb_strlen(trim($facility), 'UTF-8') > 80) {
                    $errors['facilities'] = 'Setiap fasilitas harus berisi 1–80 karakter.';
                    break;
                }
                $cleanFacilities[] = trim($facility);
            }
            $facilities = $cleanFacilities;
        }
    }

    $capacity = $payload['capacity'] ?? null;
    if ($capacity === '') $capacity = null;
    if ($capacity !== null && ((!is_int($capacity) && !is_string($capacity)) ||
        preg_match('/^(?:0|[1-9]\d{0,8})$/D', (string) $capacity) !== 1)) {
        $errors['capacity'] = 'Kapasitas harus bilangan bulat nonnegatif atau kosong.';
    }

    $isActive = $payload['is_active'] ?? true;
    if (!is_bool($isActive)) $errors['is_active'] = 'is_active harus berupa boolean.';

    return [
        'errors' => $errors,
        'values' => [
            'name' => $name,
            'location_type' => $locationType,
            'address' => $address,
            'area' => $area,
            'subdistrict' => $subdistrict,
            'latitude' => $coordinates['latitude'] ?? null,
            'longitude' => $coordinates['longitude'] ?? null,
            'facilities_json' => $facilities === null ? null : json_encode(array_values($facilities), JSON_UNESCAPED_UNICODE),
            'capacity' => $capacity === null ? null : (int) $capacity,
            'contact' => $contact,
            'operating_hours' => $operatingHours,
            'operational_status' => $operationalStatus,
            'source_name' => $source,
            'is_active' => $isActive ? 1 : 0,
        ],
    ];
}

function evacuation_public_payload(array $row): array
{
    $facilities = null;
    if ($row['facilities_json'] !== null) {
        $decoded = json_decode((string) $row['facilities_json'], true);
        $facilities = is_array($decoded) ? array_values($decoded) : null;
    }
    $updated = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', (string) $row['updated_at'], new DateTimeZone('UTC'));
    return [
        'id' => (string) $row['id'],
        'name' => (string) $row['name'],
        'location_type' => (string) $row['location_type'],
        'address' => $row['address'] === null ? null : (string) $row['address'],
        'area' => (string) $row['area'],
        'subdistrict' => $row['subdistrict'] === null ? null : (string) $row['subdistrict'],
        'latitude' => (float) $row['latitude'],
        'longitude' => (float) $row['longitude'],
        'facilities' => $facilities,
        'capacity' => $row['capacity'] === null ? null : (int) $row['capacity'],
        'contact' => $row['contact'] === null ? null : (string) $row['contact'],
        'operating_hours' => $row['operating_hours'] === null ? null : (string) $row['operating_hours'],
        'operational_status' => $row['operational_status'] === null ? null : (string) $row['operational_status'],
        'source_name' => $row['source_name'] === null ? null : (string) $row['source_name'],
        'is_active' => (bool) $row['is_active'],
        'updated_at' => $updated === false ? null : $updated->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d\TH:i:sP'),
    ];
}
