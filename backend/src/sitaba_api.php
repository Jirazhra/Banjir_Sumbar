<?php
declare(strict_types=1);

const SITABA_WATER_LEVEL_URL = 'https://sitaba.pu.go.id/api/public/kesiapsiagaan/ketinggian_air';
const SITABA_CACHE_TTL_SECONDS = 300;
const SITABA_MEASUREMENT_STALE_SECONDS = 86400;
const SITABA_MANAGER = 'BWS SUMATERA V';

function sitaba_http_fetch(): array
{
    if (!function_exists('curl_init')) throw new RuntimeException('cURL tidak tersedia.');
    $handle = curl_init(SITABA_WATER_LEVEL_URL);
    if ($handle === false) throw new RuntimeException('Tidak dapat menyiapkan koneksi SITABA.');
    $proxy = getenv('SITABA_HTTP_PROXY');
    curl_setopt_array($handle, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_CONNECTTIMEOUT => 4,
        CURLOPT_TIMEOUT => 10,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_PROXY => $proxy === false ? '' : $proxy,
        CURLOPT_HTTPHEADER => ['Accept: application/json'],
        CURLOPT_USERAGENT => 'BanjirSumbar/1.0 (public SITABA data integration)',
    ]);
    $body = curl_exec($handle);
    $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
    curl_close($handle);
    if (!is_string($body) || $status !== 200) throw new RuntimeException('SITABA tidak dapat dihubungi.');
    $decoded = json_decode($body, true);
    if (!is_array($decoded) || !array_is_list($decoded)) throw new UnexpectedValueException('Respons SITABA bukan daftar JSON yang valid.');
    return $decoded;
}

function sitaba_source_time(mixed $value): ?string
{
    if (!is_string($value) || trim($value) === '') return null;
    try {
        // All selected posts are in West Sumatra (WIB). SITABA omits offsets.
        return (new DateTimeImmutable($value, new DateTimeZone('Asia/Jakarta')))
            ->setTimezone(new DateTimeZone('Asia/Jakarta'))
            ->format(DateTimeInterface::ATOM);
    } catch (Throwable) {
        return null;
    }
}

function sitaba_normalize_rows(array $rows, DateTimeImmutable $now): array
{
    $normalized = [];
    foreach ($rows as $row) {
        if (!is_array($row) || strtoupper(trim((string) ($row['pengelola'] ?? ''))) !== SITABA_MANAGER) continue;
        $name = trim((string) ($row['name'] ?? ''));
        $coordinate = $row['coordinate'] ?? null;
        if ($name === '' || !is_string($coordinate)) continue;
        $parts = array_map('trim', explode(',', $coordinate));
        if (count($parts) !== 2 || !is_numeric($parts[0]) || !is_numeric($parts[1])) continue;
        $longitude = (float) $parts[0];
        $latitude = (float) $parts[1];
        // Broad Sumatera Barat envelope; reject unrelated BWS records before exposing them.
        if (!is_finite($longitude) || !is_finite($latitude) || $longitude < 98.0 || $longitude > 103.0 || $latitude < -4.0 || $latitude > 2.0) continue;
        $level = is_numeric($row['water_level'] ?? null) ? (float) $row['water_level'] : null;
        $measuredAt = sitaba_source_time($row['time_stamp'] ?? null);
        $retrievedAt = sitaba_source_time($row['tgl_tarik'] ?? null);
        $measuredInstant = $measuredAt === null ? null : new DateTimeImmutable($measuredAt);
        $ageSeconds = $measuredInstant === null ? null : $now->getTimestamp() - $measuredInstant->getTimestamp();
        $color = is_string($row['color'] ?? null) && preg_match('/^#[0-9a-fA-F]{6}$/D', $row['color']) === 1
            ? strtoupper($row['color'])
            : null;
        $normalized[] = [
            'id' => is_string($row['asset_key'] ?? null) && trim($row['asset_key']) !== ''
                ? trim($row['asset_key'])
                : hash('sha256', $name . '|' . $coordinate),
            'name' => $name,
            'manager' => SITABA_MANAGER,
            'longitude' => $longitude,
            'latitude' => $latitude,
            'water_level' => $level,
            'status' => is_string($row['status'] ?? null) && trim($row['status']) !== '' ? trim($row['status']) : null,
            'measured_at' => $measuredAt,
            'source_retrieved_at' => $retrievedAt,
            'measurement_stale' => $ageSeconds === null || $ageSeconds > SITABA_MEASUREMENT_STALE_SECONDS,
            'status_color' => $color,
        ];
    }
    usort($normalized, static fn(array $a, array $b): int => strcmp($a['name'], $b['name']));
    return $normalized;
}

function sitaba_cache_read(string $cachePath): ?array
{
    if (!is_file($cachePath)) return null;
    $decoded = json_decode((string) @file_get_contents($cachePath), true);
    if (!is_array($decoded) || !is_string($decoded['fetched_at'] ?? null) || !is_array($decoded['stations'] ?? null)) return null;
    return $decoded;
}

function sitaba_stations(
    ?callable $fetch = null,
    ?string $cachePath = null,
    ?DateTimeImmutable $now = null,
): array {
    $now = ($now ?? new DateTimeImmutable('now', new DateTimeZone('Asia/Jakarta')))->setTimezone(new DateTimeZone('Asia/Jakarta'));
    $cachePath ??= dirname(__DIR__) . '/storage/sitaba-cache/water-level.json';
    $cached = sitaba_cache_read($cachePath);
    if ($cached !== null) {
        $cachedAt = sitaba_source_time($cached['fetched_at']);
        if ($cachedAt !== null && $now->getTimestamp() - (new DateTimeImmutable($cachedAt))->getTimestamp() < SITABA_CACHE_TTL_SECONDS) {
            return ['source' => 'SITABA', 'manager' => SITABA_MANAGER, 'fetched_at' => $cachedAt, 'cache_stale' => false, 'stations' => $cached['stations']];
        }
    }
    try {
        $rows = ($fetch ?? 'sitaba_http_fetch')();
        if (!is_array($rows) || !array_is_list($rows)) throw new UnexpectedValueException('Respons SITABA tidak valid.');
        $stations = sitaba_normalize_rows($rows, $now);
        $entry = ['fetched_at' => $now->format(DateTimeInterface::ATOM), 'stations' => $stations];
        $directory = dirname($cachePath);
        if (!is_dir($directory) && !@mkdir($directory, 0770, true) && !is_dir($directory)) {
            throw new RuntimeException('Direktori cache SITABA tidak dapat dibuat.');
        }
        if (@file_put_contents($cachePath, json_encode($entry, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE), LOCK_EX) === false) {
            throw new RuntimeException('Cache SITABA tidak dapat disimpan.');
        }
        return ['source' => 'SITABA', 'manager' => SITABA_MANAGER, 'fetched_at' => $entry['fetched_at'], 'cache_stale' => false, 'stations' => $stations];
    } catch (Throwable $error) {
        if ($cached !== null) {
            return ['source' => 'SITABA', 'manager' => SITABA_MANAGER, 'fetched_at' => $cached['fetched_at'], 'cache_stale' => true, 'stations' => $cached['stations']];
        }
        throw $error;
    }
}
