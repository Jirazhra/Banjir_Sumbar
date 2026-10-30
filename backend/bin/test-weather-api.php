<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/weather_api.php';

$cache = sys_get_temp_dir() . '/banjir-weather-test-' . bin2hex(random_bytes(6));
$passes = 0;
function weather_expect(bool $condition, string $message): void { global $passes; if (!$condition) throw new RuntimeException('Gagal: ' . $message); ++$passes; fwrite(STDOUT, 'LULUS: ' . $message . PHP_EOL); }
function weather_fixture(string $code = WEATHER_DEFAULT_CODE): array
{
    return ['lokasi' => ['adm4' => $code, 'provinsi' => 'Sumatera Barat'], 'data' => [['cuaca' => [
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
    $response = weather_forecast(WEATHER_DEFAULT_CODE, static function (string $code) use (&$calls): array { ++$calls; return weather_fixture($code); }, $cache, $now);
    weather_expect(count($response['forecasts']) === 2 && $response['forecasts'][0]['t'] === 0.0 && $response['forecasts'][0]['ws'] === 0.0, 'struktur dinormalisasi dan nilai nol dipertahankan');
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
}
fwrite(STDOUT, "Tes API cuaca selesai: $passes pemeriksaan lulus. Cache DATA UJI sementara dibersihkan.\n");
