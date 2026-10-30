<?php
declare(strict_types=1);

const EVACUATION_GEOCODING_CACHE_SECONDS = 2592000;

final class EvacuationGeocodingException extends RuntimeException
{
    public function __construct(
        public readonly string $reason,
        string $message,
        public readonly ?int $upstreamStatus = null,
        public readonly ?int $curlErrno = null,
    ) {
        parent::__construct($message);
    }

    public function responseStatus(): int
    {
        return match ($this->reason) {
            'provider_rate_limited' => 429,
            'address_not_found' => 404,
            default => 502,
        };
    }
}

function evacuation_geocoding_fetch(string $url): mixed
{
    if (!function_exists('curl_init')) throw new EvacuationGeocodingException('configuration_error', 'Ekstensi cURL PHP belum aktif.');
    $handle = curl_init($url);
    if ($handle === false) throw new EvacuationGeocodingException('configuration_error', 'Koneksi geocoding tidak dapat disiapkan.');
    $proxy = getenv('EVACUATION_GEOCODER_HTTP_PROXY');
    curl_setopt_array($handle, [
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_FOLLOWLOCATION => false,
        CURLOPT_CONNECTTIMEOUT => 4,
        CURLOPT_TIMEOUT => 10,
        CURLOPT_SSL_VERIFYPEER => true,
        CURLOPT_PROXY => $proxy === false ? '' : $proxy,
        CURLOPT_USERAGENT => 'BanjirSumbar/1.0 (admin evacuation location search)',
        CURLOPT_HTTPHEADER => ['Accept: application/json'],
    ]);
    $body = curl_exec($handle);
    $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
    $curlErrno = curl_errno($handle);
    curl_close($handle);
    if (!is_string($body)) {
        if ($curlErrno === 60) {
            throw new EvacuationGeocodingException('tls_certificate_error', 'Sertifikat HTTPS layanan geocoding tidak dapat diverifikasi. Periksa pengaturan CA PHP.', $status ?: null, $curlErrno);
        }
        throw new EvacuationGeocodingException('connection_error', 'Tidak dapat terhubung ke layanan geocoding. Periksa koneksi server atau pengaturan proxy.', $status ?: null, $curlErrno ?: null);
    }
    if ($status === 429) {
        throw new EvacuationGeocodingException('provider_rate_limited', 'Layanan geocoding sedang membatasi permintaan. Tunggu sebentar sebelum mencoba lagi.', $status);
    }
    if ($status === 401 || $status === 403) {
        throw new EvacuationGeocodingException('provider_rejected', 'Layanan geocoding menolak permintaan dari server.', $status);
    }
    if ($status !== 200) {
        throw new EvacuationGeocodingException('provider_unavailable', 'Layanan geocoding sedang tidak tersedia.', $status);
    }
    $decoded = json_decode($body, true);
    if (!is_array($decoded)) throw new EvacuationGeocodingException('invalid_response', 'Respons layanan geocoding tidak valid.', $status);
    return $decoded;
}

function evacuation_geocoding_url(string $operation, array $input): string
{
    $base = getenv('EVACUATION_GEOCODER_BASE_URL');
    if ($base === false || trim($base) === '') $base = 'https://nominatim.openstreetmap.org';
    $parts = parse_url($base);
    if (!is_array($parts) || !in_array(strtolower((string) ($parts['scheme'] ?? '')), ['https'], true)
        || empty($parts['host']) || isset($parts['user']) || isset($parts['pass']) || isset($parts['query']) || isset($parts['fragment'])) {
        throw new RuntimeException('Konfigurasi layanan geocoding tidak valid.');
    }
    $endpoint = rtrim($base, '/') . ($operation === 'search' ? '/search' : '/reverse');
    return $endpoint . '?' . http_build_query($input, '', '&', PHP_QUERY_RFC3986);
}

function evacuation_geocoding_rate_limited_fetch(string $url, string $cacheDirectory, ?callable $fetch = null): mixed
{
    $lock = fopen($cacheDirectory . '/request-rate.lock', 'c');
    if ($lock === false) throw new RuntimeException('Pengatur permintaan geocoding tidak tersedia.');
    try {
        if (!flock($lock, LOCK_EX)) throw new RuntimeException('Permintaan geocoding sedang diproses.');
        $lastPath = $cacheDirectory . '/last-request.json';
        $lastRequest = is_file($lastPath) ? json_decode((string) file_get_contents($lastPath), true) : null;
        $lastAt = is_array($lastRequest) && is_numeric($lastRequest['at'] ?? null) ? (float) $lastRequest['at'] : 0.0;
        $waitMicros = (int) ceil(max(0.0, 1.0 - (microtime(true) - $lastAt)) * 1000000);
        if ($waitMicros > 0) usleep($waitMicros);
        try {
            return ($fetch ?? 'evacuation_geocoding_fetch')($url);
        } finally {
            $temporary = $lastPath . '.' . bin2hex(random_bytes(5)) . '.tmp';
            file_put_contents($temporary, json_encode(['at' => microtime(true)], JSON_THROW_ON_ERROR), LOCK_EX);
            rename($temporary, $lastPath);
        }
    } finally {
        flock($lock, LOCK_UN);
        fclose($lock);
    }
}

function evacuation_geocoding_response(string $operation, mixed $source): array
{
    if ($operation === 'reverse') {
        if (!is_array($source) || !is_string($source['display_name'] ?? null)) {
            throw new EvacuationGeocodingException('address_not_found', 'Alamat untuk titik ini tidak ditemukan.');
        }
        return ['address' => $source['display_name']];
    }
    if (!is_array($source)) throw new RuntimeException('Respons pencarian lokasi tidak valid.');
    $results = [];
    foreach ($source as $row) {
        if (!is_array($row) || !is_string($row['display_name'] ?? null) || !is_numeric($row['lat'] ?? null) || !is_numeric($row['lon'] ?? null)) continue;
        $lat = (float) $row['lat'];
        $lon = (float) $row['lon'];
        if (!is_finite($lat) || $lat < -90 || $lat > 90 || !is_finite($lon) || $lon < -180 || $lon > 180) continue;
        $address = is_array($row['address'] ?? null) ? $row['address'] : [];
        $state = strtolower((string) ($address['state'] ?? ''));
        $display = strtolower($row['display_name']);
        if (!preg_match('/sumatera barat|sumatra barat|west sumatra/', $state . ' ' . $display)) continue;
        $name = is_string($row['name'] ?? null) && trim($row['name']) !== '' ? trim($row['name']) : $row['display_name'];
        $results[] = ['name' => $name, 'display_name' => $row['display_name'], 'latitude' => $lat, 'longitude' => $lon];
    }
    return ['results' => array_slice($results, 0, 5)];
}

function evacuation_geocoding_lookup(string $operation, array $payload, ?string $cacheDirectory = null, ?callable $fetch = null): array
{
    $input = [];
    if ($operation === 'search') {
        $query = trim((string) ($payload['query'] ?? ''));
        if (mb_strlen($query, 'UTF-8') < 3 || mb_strlen($query, 'UTF-8') > 160) throw new InvalidArgumentException('Masukkan nama tempat atau alamat (3 sampai 160 karakter).');
        if (!preg_match('/sumatera\s+barat|sumatra\s+barat|west\s+sumatra/i', $query)) $query .= ', Sumatera Barat';
        $input = ['q' => $query . ', Indonesia', 'countrycodes' => 'id', 'format' => 'jsonv2', 'addressdetails' => 1, 'limit' => 5, 'accept-language' => 'id'];
    } elseif ($operation === 'reverse') {
        foreach (['latitude' => [-90, 90], 'longitude' => [-180, 180]] as $key => [$min, $max]) {
            $value = $payload[$key] ?? null;
            if ((!is_int($value) && !is_float($value) && !is_string($value)) || !is_numeric($value)
                || !is_finite((float) $value) || (float) $value < $min || (float) $value > $max) {
                throw new InvalidArgumentException('Koordinat titik peta tidak valid.');
            }
            $input[$key === 'latitude' ? 'lat' : 'lon'] = number_format((float) $value, 6, '.', '');
        }
        $input += ['format' => 'jsonv2', 'addressdetails' => 1, 'zoom' => 18, 'accept-language' => 'id'];
    } else {
        throw new InvalidArgumentException('Operasi pencarian lokasi tidak dikenal.');
    }

    $cacheDirectory ??= dirname(__DIR__) . '/storage/geocoding-cache';
    if (!is_dir($cacheDirectory) && !mkdir($cacheDirectory, 0770, true) && !is_dir($cacheDirectory)) throw new RuntimeException('Cache geocoding tidak dapat dibuat.');
    $provider = getenv('EVACUATION_GEOCODER_BASE_URL') ?: 'https://nominatim.openstreetmap.org';
    $cachePath = $cacheDirectory . '/' . hash('sha256', $provider . ':' . $operation . ':' . json_encode($input, JSON_THROW_ON_ERROR)) . '.json';
    $cacheLock = fopen($cachePath . '.lock', 'c');
    if ($cacheLock === false) throw new RuntimeException('Cache geocoding tidak dapat dikunci.');
    try {
        if (!flock($cacheLock, LOCK_EX)) throw new RuntimeException('Cache geocoding sedang diproses.');
        $cached = is_file($cachePath) ? json_decode((string) file_get_contents($cachePath), true) : null;
        if (is_array($cached) && (int) ($cached['expires_at'] ?? 0) > time() && is_array($cached['response'] ?? null)) return $cached['response'];
        $url = evacuation_geocoding_url($operation, $input);
        $raw = evacuation_geocoding_rate_limited_fetch($url, $cacheDirectory, $fetch);
        $response = evacuation_geocoding_response($operation, $raw);
        $entry = ['expires_at' => time() + EVACUATION_GEOCODING_CACHE_SECONDS, 'response' => $response];
        $temporary = $cachePath . '.' . bin2hex(random_bytes(5)) . '.tmp';
        if (file_put_contents($temporary, json_encode($entry, JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE), LOCK_EX) === false || !rename($temporary, $cachePath)) throw new RuntimeException('Cache geocoding gagal disimpan.');
        return $response;
    } finally {
        flock($cacheLock, LOCK_UN);
        fclose($cacheLock);
    }
}
