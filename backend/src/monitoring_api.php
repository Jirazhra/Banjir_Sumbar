<?php
declare(strict_types=1);

require_once __DIR__ . '/admin_auth.php';

function monitoring_error(int $status, string $message, array $errors = []): never
{
    $payload = ['success' => false, 'message' => $message];
    if ($errors !== []) $payload['errors'] = $errors;
    json_response($status, $payload);
}

function monitoring_read_json(): array
{
    if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 16384) monitoring_error(413, 'Ukuran permintaan terlalu besar.');
    if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
        monitoring_error(415, 'Content-Type harus application/json.');
    }
    $payload = json_decode((string) file_get_contents('php://input'), true);
    if (!is_array($payload)) monitoring_error(400, 'JSON permintaan tidak valid.');
    return $payload;
}

function monitoring_text(array $payload, string $key, int $max, bool $required = true): ?string
{
    $value = $payload[$key] ?? null;
    if ($value === null && !$required) return null;
    if (!is_string($value)) return null;
    $value = trim($value);
    if (($required && $value === '') || mb_strlen($value, 'UTF-8') > $max) return null;
    return $value;
}

function monitoring_decimal(mixed $value, int $precision, bool $positiveOnly = false, bool $allowNegative = false): ?string
{
    if (!is_string($value) && !is_int($value) && !is_float($value)) return null;
    $raw = trim((string) $value);
    $sign = $allowNegative ? '[+-]?' : '';
    if (strlen($raw) > 40 || preg_match('/^' . $sign . '(?:0|[1-9]\d*)(?:\.\d{1,' . $precision . '})?$/D', $raw) !== 1) return null;
    $integerPart = explode('.', ltrim($raw, '+-'), 2)[0];
    if (strlen($integerPart) > 10 - $precision) return null;
    if ($positiveOnly && (float) $raw <= 0) return null;
    return $raw;
}

function monitoring_datetime_utc(mixed $value): ?DateTimeImmutable
{
    if (!is_string($value)) return null;
    $value = trim($value);
    $withOffset = preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:Z|[+-]\d{2}:\d{2})$/D', $value) === 1;
    $local = preg_match('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}$/D', $value) === 1;
    if (!$withOffset && !$local) return null;
    if (str_ends_with($value, 'Z')) $value = substr($value, 0, -1) . '+00:00';
    $format = $withOffset ? '!Y-m-d\TH:i:sP' : '!Y-m-d\TH:i:s';
    $date = DateTimeImmutable::createFromFormat($format, $value, new DateTimeZone('Asia/Jakarta'));
    $errors = DateTimeImmutable::getLastErrors();
    if ($date === false || ($errors !== false && ($errors['warning_count'] > 0 || $errors['error_count'] > 0))) return null;
    return $date->setTimezone(new DateTimeZone('UTC'));
}

function monitoring_public_datetime(?string $utc): ?string
{
    if ($utc === null) return null;
    $date = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', $utc, new DateTimeZone('UTC'));
    if ($date === false) return null;
    return $date->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d\TH:i:sP');
}

function monitoring_station_row(PDO $pdo, string $id): ?array
{
    $query = $pdo->prepare('SELECT * FROM monitoring_stations WHERE id = :id AND is_active = 1 LIMIT 1');
    $query->execute([':id' => $id]);
    $row = $query->fetch();
    return is_array($row) ? $row : null;
}

function monitoring_station_payload(PDO $pdo, array $row): array
{
    $id = (string) $row['id'];
    $latestWater = null;
    if (monitoring_is_capable((string) $row['station_type'], 'water_level')) {
        $water = $pdo->prepare("SELECT id, level_cm, measured_at, created_at, source_name, is_training FROM water_level_measurements WHERE station_id = :id AND COALESCE(is_training, 0) = 0 AND record_status = 'active' ORDER BY measured_at DESC, id DESC LIMIT 1");
        $water->execute([':id' => $id]);
        $latestWater = $water->fetch() ?: null;
    }
    $latestRain = null;
    if (monitoring_is_capable((string) $row['station_type'], 'rainfall')) {
        $rain = $pdo->prepare("SELECT id, rainfall_mm, measured_at, created_at, period_start, period_end, source_name, is_training FROM rainfall_measurements WHERE station_id = :id AND COALESCE(is_training, 0) = 0 AND record_status = 'active' ORDER BY COALESCE(period_end, measured_at) DESC, id DESC LIMIT 1");
        $rain->execute([':id' => $id]);
        $latestRain = $rain->fetch() ?: null;
    }

    $thresholdsSet = $row['threshold_waspada_cm'] !== null && $row['threshold_siaga_cm'] !== null && $row['threshold_bahaya_cm'] !== null;
    $status = null;
    $referenceVerified = trim((string) ($row['water_level_reference'] ?? '')) !== ''
        && trim((string) ($row['water_level_reference_source'] ?? '')) !== ''
        && $row['water_level_reference_verified_at'] !== null;
    $thresholdsVerified = $thresholdsSet
        && trim((string) ($row['threshold_source_name'] ?? '')) !== ''
        && $referenceVerified;
    $freshnessConfigured = is_numeric($row['measurement_stale_after_minutes'] ?? null)
        && (int) $row['measurement_stale_after_minutes'] > 0;
    // Legacy rows remain readable but their nullable classification/source must
    // not be promoted to operational data or used to calculate a status.
    $waterOperational = $latestWater !== null
        && (int) ($latestWater['is_training'] ?? 1) === 0
        && trim((string) ($latestWater['source_name'] ?? '')) !== '';
    $freshnessValid = $waterOperational && $freshnessConfigured
        && strtotime((string) $latestWater['measured_at'] . ' UTC') >= time() - ((int) $row['measurement_stale_after_minutes'] * 60);
    if ($thresholdsVerified && $freshnessValid) {
        $cm = (float) $latestWater['level_cm'];
        $status = $cm >= (float) $row['threshold_bahaya_cm'] ? 'bahaya'
            : ($cm >= (float) $row['threshold_siaga_cm'] ? 'siaga'
                : ($cm >= (float) $row['threshold_waspada_cm'] ? 'waspada' : 'normal'));
    }
    return [
        'id' => $id,
        'name' => (string) $row['name'],
        'area' => (string) $row['area'],
        'street_name' => $row['street_name'] === null ? null : (string) $row['street_name'],
        'station_type' => (string) $row['station_type'],
        'latitude' => (float) $row['latitude'],
        'longitude' => (float) $row['longitude'],
        'source_name' => $row['source_name'] === null ? null : (string) $row['source_name'],
        'water_level_reference' => $row['water_level_reference'] ?? null,
        'water_level_reference_source' => $row['water_level_reference_source'] ?? null,
        'water_level_reference_verified_at' => isset($row['water_level_reference_verified_at']) ? monitoring_public_datetime((string) $row['water_level_reference_verified_at']) : null,
        'threshold_source_name' => $row['threshold_source_name'] ?? null,
        'measurement_stale_after_minutes' => $freshnessConfigured ? (int) $row['measurement_stale_after_minutes'] : null,
        'water_level_data_state' => $latestWater === null ? 'missing' : (!$waterOperational ? 'unclassified_legacy' : (!$freshnessConfigured ? 'freshness_unconfigured' : ($freshnessValid ? 'within_configured_window' : 'stale'))),
        'thresholds_cm' => $thresholdsSet ? [
            'waspada' => (float) $row['threshold_waspada_cm'],
            'siaga' => (float) $row['threshold_siaga_cm'],
            'bahaya' => (float) $row['threshold_bahaya_cm'],
        ] : null,
        'thresholds_verified' => $thresholdsVerified,
        'status' => $status,
        'latest_water_level' => $latestWater === null ? null : [
            'id' => (int) $latestWater['id'],
            'value_cm' => (float) $latestWater['level_cm'],
            'measured_at' => monitoring_public_datetime((string) $latestWater['measured_at']),
            'recorded_at' => monitoring_public_datetime((string) $latestWater['created_at']),
            'source_name' => $latestWater['source_name'],
            'data_classification' => $latestWater['is_training'] === null ? 'unclassified_legacy' : 'operational',
        ],
        'latest_rainfall' => $latestRain === null ? null : [
            'id' => (int) $latestRain['id'],
            'value_mm' => (float) $latestRain['rainfall_mm'],
            'measured_at' => monitoring_public_datetime((string) $latestRain['measured_at']),
            'recorded_at' => monitoring_public_datetime((string) $latestRain['created_at']),
            'period_start' => isset($latestRain['period_start']) ? monitoring_public_datetime((string) $latestRain['period_start']) : null,
            'period_end' => isset($latestRain['period_end']) ? monitoring_public_datetime((string) $latestRain['period_end']) : null,
            'source_name' => $latestRain['source_name'],
            'data_classification' => $latestRain['is_training'] === null ? 'unclassified_legacy' : 'operational',
        ],
    ];
}

function monitoring_is_capable(string $type, string $measurement): bool
{
    return match ($measurement) {
        'water_level' => in_array($type, ['awlr', 'awlr_arr'], true),
        'rainfall' => in_array($type, ['arr', 'awlr_arr'], true),
        default => false,
    };
}

function monitoring_validate_station(array $payload, bool $allowUnverifiedLegacyThresholds = false, bool $preserveLegacyReference = false): array
{
    $errors = [];
    $name = monitoring_text($payload, 'name', 160);
    $area = monitoring_text($payload, 'area', 160);
    $street = monitoring_text($payload, 'street_name', 200, false);
    $source = monitoring_text($payload, 'source_name', 160, false);
    $waterReference = monitoring_text($payload, 'water_level_reference', 255, false);
    $waterReferenceSource = monitoring_text($payload, 'water_level_reference_source', 255, false);
    $thresholdSource = monitoring_text($payload, 'threshold_source_name', 255, false);
    $referenceVerifiedAt = monitoring_datetime_utc($payload['water_level_reference_verified_at'] ?? null);
    $freshnessRaw = $payload['measurement_stale_after_minutes'] ?? null;
    $freshness = null;
    if ($freshnessRaw !== null && $freshnessRaw !== '') {
        if ((!is_int($freshnessRaw) && !(is_string($freshnessRaw) && ctype_digit($freshnessRaw))) || (int) $freshnessRaw < 1 || (int) $freshnessRaw > 525600) {
            $errors['measurement_stale_after_minutes'] = 'Batas kesegaran harus 1 sampai 525600 menit atau dikosongkan.';
        } else $freshness = (int) $freshnessRaw;
    }
    $type = $payload['station_type'] ?? null;
    $lat = monitoring_decimal($payload['latitude'] ?? null, 7, false, true);
    $lon = monitoring_decimal($payload['longitude'] ?? null, 7, false, true);
    if ($name === null) $errors['name'] = 'Nama pos wajib diisi (maksimal 160 karakter).';
    if ($area === null) $errors['area'] = 'Wilayah wajib diisi (maksimal 160 karakter).';
    if (!is_string($type) || !in_array($type, ['awlr', 'arr', 'awlr_arr', 'cctv'], true)) $errors['station_type'] = 'Tipe harus awlr, arr, awlr_arr, atau cctv.';
    if ($referenceVerifiedAt !== null && $referenceVerifiedAt > new DateTimeImmutable('now', new DateTimeZone('UTC'))) $errors['water_level_reference_verified_at'] = 'Waktu verifikasi referensi tidak boleh di masa depan.';
    if (isset($payload['water_level_reference_verified_at']) && $payload['water_level_reference_verified_at'] !== null && $payload['water_level_reference_verified_at'] !== '' && $referenceVerifiedAt === null) $errors['water_level_reference_verified_at'] = 'Waktu verifikasi harus berupa ISO 8601 ber-offset atau waktu lokal WIB.';
    $referencePartsProvided = $waterReference !== null || $waterReferenceSource !== null || $referenceVerifiedAt !== null;
    $referenceComplete = $waterReference !== null && $waterReferenceSource !== null && $referenceVerifiedAt !== null;
    if ($referencePartsProvided && !$referenceComplete && !$preserveLegacyReference) {
        if ($waterReference === null) $errors['water_level_reference'] = 'Uraian acuan wajib dilengkapi bersama sumber dokumen dan waktu verifikasi.';
        if ($waterReferenceSource === null) $errors['water_level_reference_source'] = 'Sumber dokumen wajib dilengkapi bersama uraian acuan dan waktu verifikasi.';
        if ($referenceVerifiedAt === null) $errors['water_level_reference_verified_at'] = 'Waktu verifikasi wajib dilengkapi bersama uraian acuan dan sumber dokumen.';
    }
    if ($lat === null || (float) $lat < -90 || (float) $lat > 90) $errors['latitude'] = 'Lintang harus berupa angka antara -90 dan 90.';
    if ($lon === null || (float) $lon < -180 || (float) $lon > 180) $errors['longitude'] = 'Bujur harus berupa angka antara -180 dan 180.';

    $thresholdKeys = ['threshold_waspada_cm', 'threshold_siaga_cm', 'threshold_bahaya_cm'];
    $provided = array_filter($thresholdKeys, static fn(string $key): bool => array_key_exists($key, $payload) && $payload[$key] !== null && $payload[$key] !== '');
    $thresholds = [];
    if ($provided !== [] && count($provided) !== 3) {
        $errors['thresholds_cm'] = 'Semua ambang harus diisi bersama atau seluruhnya dikosongkan.';
    } elseif (count($provided) === 3) {
        if (!$allowUnverifiedLegacyThresholds && ($thresholdSource === null || $thresholdSource === '')) $errors['threshold_source_name'] = 'Sumber resmi ambang wajib dicantumkan.';
        if (!$allowUnverifiedLegacyThresholds && !$referenceComplete) $errors['water_level_reference'] = 'Ambang hanya dapat disimpan jika acuan muka air sudah diverifikasi.';
        foreach ($thresholdKeys as $key) {
            $thresholds[$key] = monitoring_decimal($payload[$key], 2, true);
            if ($thresholds[$key] === null) $errors[$key] = 'Ambang harus berupa angka positif dengan maksimal dua desimal.';
        }
        if (!isset($errors['threshold_waspada_cm'], $errors['threshold_siaga_cm'], $errors['threshold_bahaya_cm'])
            && ((float) $thresholds[$thresholdKeys[0]] > (float) $thresholds[$thresholdKeys[1]] || (float) $thresholds[$thresholdKeys[1]] > (float) $thresholds[$thresholdKeys[2]])) {
            $errors['thresholds_cm'] = 'Ambang harus berurutan Waspada ≤ Siaga ≤ Bahaya.';
        }
    } else {
        $thresholds = array_fill_keys($thresholdKeys, null);
    }
    return [$errors, [
        'name' => $name, 'area' => $area, 'street_name' => $street,
        'station_type' => $type, 'latitude' => $lat, 'longitude' => $lon,
        'source_name' => $source,
        'water_level_reference' => $waterReference,
        'water_level_reference_source' => $waterReferenceSource,
        'water_level_reference_verified_at' => $referenceVerifiedAt?->format('Y-m-d H:i:s'),
        'threshold_source_name' => $thresholdSource,
        'measurement_stale_after_minutes' => $freshness,
        'threshold_waspada_cm' => $thresholds['threshold_waspada_cm'] ?? null,
        'threshold_siaga_cm' => $thresholds['threshold_siaga_cm'] ?? null,
        'threshold_bahaya_cm' => $thresholds['threshold_bahaya_cm'] ?? null,
    ]];
}
