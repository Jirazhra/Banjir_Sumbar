<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/evacuation_geocoding_api.php';

$storage = realpath(dirname(__DIR__) . '/storage');
if (!is_string($storage)) throw new RuntimeException('Direktori storage tidak ditemukan.');
$cacheDirectory = $storage . '/geocoding-test-' . bin2hex(random_bytes(8));
$calls = [];
$fetch = static function (string $url) use (&$calls): array {
    $parts = parse_url($url);
    parse_str((string) ($parts['query'] ?? ''), $query);
    $calls[] = ['at' => microtime(true), 'path' => $parts['path'] ?? '', 'query' => $query];
    if (($parts['path'] ?? '') === '/search' && str_contains((string) ($query['q'] ?? ''), 'NO_RESULT')) return [];
    if (($parts['path'] ?? '') === '/search') {
        return [
            ['name' => 'Padang DATA UJI', 'display_name' => 'Padang, Sumatera Barat, Indonesia', 'lat' => '-0.95', 'lon' => '100.36', 'address' => ['state' => 'Sumatera Barat']],
            ['name' => 'Lokasi luar provinsi DATA UJI', 'display_name' => 'Pekanbaru, Riau, Indonesia', 'lat' => '0.5', 'lon' => '101.4', 'address' => ['state' => 'Riau']],
        ];
    }
    return ['display_name' => 'Alamat reverse DATA UJI'];
};
$passes = 0;
$exit = 0;

function geocoding_expect(bool $condition, string $label, int &$passes): void
{
    if (!$condition) throw new RuntimeException('Gagal: ' . $label);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $label . PHP_EOL);
}

try {
    $search = evacuation_geocoding_lookup('search', ['query' => 'Padang'], $cacheDirectory, $fetch);
    geocoding_expect(count($search['results'] ?? []) === 1 && ($search['results'][0]['latitude'] ?? null) === -0.95, 'hasil pencarian hanya menyajikan kandidat yang cocok wilayah Sumatera Barat', $passes);
    geocoding_expect(($calls[0]['query']['countrycodes'] ?? null) === 'id' && str_contains((string) ($calls[0]['query']['q'] ?? ''), 'Sumatera Barat'), 'kueri Nominatim dibatasi ke Indonesia dan konteks Sumatera Barat', $passes);
    $cached = evacuation_geocoding_lookup('search', ['query' => 'Padang'], $cacheDirectory, $fetch);
    geocoding_expect($cached === $search && count($calls) === 1, 'hasil pencarian tersimpan pada cache dan permintaan berulang tidak dikirim', $passes);

    $reverse = evacuation_geocoding_lookup('reverse', ['latitude' => -0.95, 'longitude' => 100.36], $cacheDirectory, $fetch);
    geocoding_expect(($reverse['address'] ?? null) === 'Alamat reverse DATA UJI', 'reverse geocoding mengembalikan alamat sumber tanpa membuat data lain', $passes);
    geocoding_expect(($calls[1]['query']['lat'] ?? null) === '-0.950000' && ($calls[1]['query']['lon'] ?? null) === '100.360000', 'reverse lookup memakai koordinat pin yang diberikan', $passes);
    geocoding_expect(($calls[1]['at'] - $calls[0]['at']) >= 0.95, 'permintaan keluar dipisahkan setidaknya satu detik', $passes);

    try {
        evacuation_geocoding_lookup('reverse', ['latitude' => 91, 'longitude' => 100], $cacheDirectory, $fetch);
        throw new RuntimeException('Koordinat di luar rentang seharusnya ditolak.');
    } catch (InvalidArgumentException) {
        geocoding_expect(count($calls) === 2, 'koordinat invalid ditolak sebelum permintaan keluar', $passes);
    }

    $empty = evacuation_geocoding_lookup('search', ['query' => 'NO_RESULT DATA UJI'], $cacheDirectory, $fetch);
    geocoding_expect(($empty['results'] ?? null) === [], 'hasil kosong dibedakan dari kegagalan koneksi atau autentikasi', $passes);

    $rateLimited = new EvacuationGeocodingException('provider_rate_limited', 'DATA UJI', 429);
    geocoding_expect($rateLimited->responseStatus() === 429, 'pembatasan provider dipertahankan sebagai HTTP 429', $passes);

    try {
        evacuation_geocoding_response('reverse', ['error' => 'Unable to geocode']);
        throw new RuntimeException('Alamat reverse yang tidak ditemukan seharusnya ditandai kosong.');
    } catch (EvacuationGeocodingException $error) {
        geocoding_expect($error->reason === 'address_not_found' && $error->responseStatus() === 404, 'alamat reverse kosong dibedakan dari kegagalan koneksi', $passes);
    }
} catch (Throwable $error) {
    fwrite(STDERR, 'Tes berhenti: ' . $error->getMessage() . PHP_EOL);
    $exit = 1;
} finally {
    if (is_dir($cacheDirectory)) {
        foreach (scandir($cacheDirectory) ?: [] as $entry) {
            if ($entry === '.' || $entry === '..') continue;
            $path = $cacheDirectory . DIRECTORY_SEPARATOR . $entry;
            if (is_file($path) && realpath(dirname($path)) === realpath($cacheDirectory)) unlink($path);
        }
        rmdir($cacheDirectory);
    }
}
if ($exit !== 0) exit($exit);
fwrite(STDOUT, "Tes layanan geocoding selesai: $passes pemeriksaan lulus. Tidak ada permintaan internet.\n");
