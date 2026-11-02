<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/weather_api.php';

$cache = sys_get_temp_dir() . '/banjir-weather-test-' . bin2hex(random_bytes(6));
$passes = 0;
function weather_expect(bool $condition, string $message): void { global $passes; if (!$condition) throw new RuntimeException('Gagal: ' . $message); ++$passes; fwrite(STDOUT, 'LULUS: ' . $message . PHP_EOL); }
function weather_fixture(string $code = WEATHER_DEFAULT_CODE): array
{
    return ['lokasi' => ['adm4' => $code, 'provinsi' => 'Sumatera Barat', 'lat' => '-0.95', 'lon' => '100.36'], 'data' => [['cuaca' => [
        ['local_datetime' => '2026-10-26 09:00:00', 'analysis_date' => '2026-10-26T00:00:00', 'weather' => 61, 'weather_desc' => 'Hujan Ringan', 't' => 0, 'hu' => 80, 'ws' => 0, 'wd' => 'N', 'tcc' => 0, 'vs_text' => '10 km'],
        ['local_datetime' => '2026-10-27 12:00:00', 'analysis_date' => '2026-10-26T00:00:00', 'weather' => 3, 'weather_desc' => 'Berawan', 't' => 28],
    ]]]];
}
try {
    weather_expect(weather_location(WEATHER_DEFAULT_CODE) !== null, 'kode default Belakang Pondok diizinkan');
    weather_expect(weather_locations_for_parent('13.71.01')[0]['code'] === WEATHER_DEFAULT_CODE, 'hierarki lokasi mengembalikan kelurahan dari induk yang valid');
    $locations = weather_locations();
    $codes = array_column($locations, null, 'code');
    $regencies = count(array_filter($locations, static fn(array $item): bool => $item['level'] === 'regency'));
    $cities = count(array_filter($locations, static fn(array $item): bool => $item['level'] === 'city'));
    $districts = count(array_filter($locations, static fn(array $item): bool => $item['level'] === 'district'));
    $villages = array_values(array_filter($locations, static fn(array $item): bool => $item['level'] === 'village'));
    $kelurahan = count(array_filter($villages, static fn(array $item): bool => str_starts_with(substr($item['code'], strrpos($item['code'], '.') + 1), '1')));
    weather_expect($regencies === 12 && $cities === 7 && $districts === 179 && count($villages) === 1265 && $kelurahan === 230, 'cakupan provinsi lengkap menurut rekap sumber: 12 kabupaten, 7 kota, 179 kecamatan, 1.265 desa/kelurahan');
    weather_expect(count(weather_locations_for_parent(null)) === 19 && count($codes) === count($locations), 'semua kabupaten/kota unik dan terhubung sebagai pilihan tingkat pertama');
    $validParents = count(array_filter($locations, static function (array $item) use ($codes): bool {
        if (($item['parent_code'] ?? null) === null) return in_array($item['level'], ['city', 'regency'], true);
        $parent = $codes[$item['parent_code']] ?? null;
        return $parent !== null && ($item['level'] === 'district'
            ? in_array($parent['level'], ['city', 'regency'], true)
            : $item['level'] === 'village' && $parent['level'] === 'district');
    }));
    weather_expect($validParents === count($locations), 'setiap kecamatan dan desa/kelurahan memiliki induk langsung yang benar');
    try { weather_forecast('11.01.01.1001', static fn() => throw new RuntimeException('must not fetch'), $cache, new DateTimeImmutable('2026-10-26T01:00:00Z')); throw new RuntimeException('Kode luar Sumbar diterima.'); }
    catch (InvalidArgumentException) { weather_expect(true, 'kode wilayah di luar allowlist ditolak sebelum menghubungi BMKG'); }
    $now = new DateTimeImmutable('2026-10-26T01:00:00Z');
    $calls = 0;
    $response = weather_forecast(WEATHER_DEFAULT_CODE, static function (string $code) use (&$calls): array { ++$calls; return weather_fixture($code); }, $cache, $now, static fn(): array => ['timezone' => 'UTC']);
    weather_expect(count($response['forecasts']) === 2 && $response['forecasts'][0]['t'] === 0.0 && $response['forecasts'][0]['ws'] === 0.0, 'struktur dinormalisasi dan nilai nol dipertahankan');
    $cacheEntry = json_decode((string)file_get_contents($cache . '/' . hash('sha256', WEATHER_DEFAULT_CODE) . '.json'), true);
    weather_expect(($cacheEntry['version'] ?? null) === WEATHER_CACHE_VERSION, 'cache menyimpan versi skema sumber terbaru');
    weather_expect($response['forecasts'][0]['source'] === 'BMKG' && $response['coordinates']['latitude'] === -0.95, 'sumber BMKG ditandai dan koordinatnya hanya diterima dari lokasi BMKG yang tervalidasi');
    $openMeteoFixture = ['timezone' => 'Asia/Jakarta', 'daily' => [
        'time' => ['2026-10-26', '2026-10-27', '2026-10-28', '2026-10-29', '2026-10-30', '2026-10-31', '2026-11-01'],
        'weather_code' => [3, 3, 61, 95, 1, 0, 2],
        'temperature_2m_min' => [22, 22, 23, 24, 23, 22, 23],
        'temperature_2m_max' => [30, 31, 31, 32, 30, 30, 31],
    ]];
    $supplemented = weather_supplement_open_meteo($response, $now, static fn(float $lat, float $lon): array => $openMeteoFixture);
    $supplement = array_values(array_filter($supplemented['forecasts'], static fn(array $slot): bool => $slot['source'] === 'Open-Meteo'));
    weather_expect(count($supplement) === 5 && $supplement[0]['temperature_min'] === 23.0 && $supplement[0]['weather_desc'] === 'Hujan ringan', 'Open-Meteo mengisi hanya tanggal kosong hingga hari ketujuh dengan ringkasan harian dan label sumber yang tepat');
    weather_expect(count(array_filter($supplemented['forecasts'], static fn(array $slot): bool => str_starts_with($slot['local_datetime'], '2026-10-26') && $slot['source'] === 'BMKG')) === 1, 'data BMKG tetap dipakai pada tanggal yang tersedia');
    $withoutFallback = weather_supplement_open_meteo($response, $now, static fn(): array => throw new RuntimeException('offline'));
    weather_expect(count($withoutFallback['forecasts']) === count($response['forecasts']), 'kegagalan Open-Meteo tidak membuang prakiraan BMKG');
    $wrongZone = weather_supplement_open_meteo($response, $now, static fn(): array => ['timezone' => 'UTC', 'daily' => $openMeteoFixture['daily']]);
    weather_expect(count($wrongZone['forecasts']) === count($response['forecasts']), 'respons dengan zona waktu yang tidak cocok tidak dipakai');
    $badCoordinates = weather_normalize_response(['lokasi' => ['adm4' => WEATHER_DEFAULT_CODE, 'provinsi' => 'Sumatera Barat', 'lat' => '99', 'lon' => '100.36'], 'data' => weather_fixture()['data']], weather_location(WEATHER_DEFAULT_CODE), $now);
    weather_expect($badCoordinates['coordinates'] === null, 'koordinat di luar wilayah Sumatera Barat ditolak');
    $legacyCache = $cache . '-legacy';
    mkdir($legacyCache, 0770, true);
    $legacyPath = $legacyCache . '/' . hash('sha256', WEATHER_DEFAULT_CODE) . '.json';
    file_put_contents($legacyPath, json_encode(['version' => 1, 'expires_at' => $now->modify('+1 hour')->format(DateTimeInterface::ATOM), 'response' => $response]));
    $legacyCalls = 0;
    $refreshed = weather_forecast(WEATHER_DEFAULT_CODE, static function (string $code) use (&$legacyCalls): array { ++$legacyCalls; return weather_fixture($code); }, $legacyCache, $now, static fn(): array => ['timezone' => 'UTC']);
    weather_expect($legacyCalls === 1 && ($refreshed['forecasts'][0]['source'] ?? null) === 'BMKG', 'cache lama tanpa penanda sumber dipaksa diperbarui');
    $nestedFixture = weather_fixture();
    $flatSlots = $nestedFixture['data'][0]['cuaca'];
    $nestedFixture['data'][0]['cuaca'] = [[$flatSlots[0]], [$flatSlots[1]]];
    $nested = weather_normalize_response($nestedFixture, weather_location(WEATHER_DEFAULT_CODE), $now);
    weather_expect(count($nested['forecasts']) === 2, 'slot BMKG dalam grup per hari berhasil diparsing');
    $cached = weather_forecast(WEATHER_DEFAULT_CODE, static function (): array { throw new RuntimeException('Cache seharusnya digunakan.'); }, $cache, $now->modify('+1 hour'));
    weather_expect($calls === 1 && $cached['stale'] === false, 'cache segar mencegah permintaan berulang');
    $stale = weather_forecast(WEATHER_DEFAULT_CODE, static function (): array { throw new RuntimeException('BMKG gagal.'); }, $cache, $now->modify('+7 hours'));
    weather_expect($stale['stale'] === true && count($stale['forecasts']) === 1, 'kegagalan upstream memakai cache lama dengan penanda dan membuang slot lewat');
    try { weather_forecast(WEATHER_DEFAULT_CODE, static function (): array { throw new WeatherLocationUnavailable('unavailable'); }, $cache, $now->modify('+8 hours')); throw new RuntimeException('Lokasi tak dilayani memakai cache lama.'); }
    catch (WeatherLocationUnavailable) { weather_expect(true, 'lokasi yang tidak dilayani BMKG tidak memakai prakiraan cache sebagai pengganti'); }
    try { weather_normalize_response(['lokasi' => [], 'data' => []], weather_location(WEATHER_DEFAULT_CODE), $now); throw new RuntimeException('Struktur kosong diterima.'); }
    catch (UnexpectedValueException) { weather_expect(true, 'struktur BMKG yang tidak sesuai ditolak'); }
    try { weather_forecast(WEATHER_DEFAULT_CODE, static fn() => throw new RuntimeException('offline'), $cache . '-empty', $now); throw new RuntimeException('Kegagalan upstream ditutupi.'); }
    catch (RuntimeException $error) { weather_expect($error->getMessage() === 'offline', 'kegagalan upstream tanpa cache tidak diganti dengan data contoh'); }
} finally {
    foreach (glob($cache . '/*') ?: [] as $file) @unlink($file);
    @rmdir($cache);
    foreach (glob($cache . '-empty/*') ?: [] as $file) @unlink($file);
    @rmdir($cache . '-empty');
    foreach (glob($cache . '-legacy/*') ?: [] as $file) @unlink($file);
    @rmdir($cache . '-legacy');
}
fwrite(STDOUT, "Tes API cuaca selesai: $passes pemeriksaan lulus. Cache DATA UJI sementara dibersihkan.\n");
