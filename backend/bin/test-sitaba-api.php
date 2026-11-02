<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/sitaba_api.php';

$temporaryDirectory = sys_get_temp_dir() . '/banjir-sitaba-test-' . bin2hex(random_bytes(6));
$cachePath = $temporaryDirectory . '/water-level.json';
$passes = 0;

function sitaba_expect(bool $condition, string $message): void
{
    global $passes;
    if (!$condition) throw new RuntimeException('Gagal: ' . $message);
    ++$passes;
    fwrite(STDOUT, 'LULUS: ' . $message . PHP_EOL);
}

$now = new DateTimeImmutable('2026-11-01T13:00:00+07:00');
$fixture = [
    [
        'asset_key' => 'source-kuranji',
        'name' => 'POS DUGA AIR BATANG KURANJI',
        'coordinate' => '100.392500,-0.920000',
        'pengelola' => 'BWS SUMATERA V',
        'water_level' => 1.14,
        'time_stamp' => '2025-06-11 05:22:22',
        'tgl_tarik' => '2025-06-11 05:31:00',
        'status' => 'siaga 4',
        'color' => '#1873F5',
    ],
    [
        'asset_key' => 'source-bungus',
        'name' => 'POS DUGA AIR BATANG BUNGUS',
        'coordinate' => '100.4311,-1.0067',
        'pengelola' => 'BWS SUMATERA V',
        'water_level' => 0.22,
        'time_stamp' => '2026-08-18 06:20:00',
        'tgl_tarik' => '2026-11-01 12:00:00',
        'status' => 'siaga 4',
        'color' => '#1873F5',
    ],
    [
        'asset_key' => 'foreign-manager',
        'name' => 'POS DI LUAR BWS V',
        'coordinate' => '100.1,-0.9',
        'pengelola' => 'BWS SUMATERA I',
        'water_level' => 99,
    ],
    [
        'asset_key' => 'bad-coordinate',
        'name' => 'POS KOORDINAT TIDAK VALID',
        'coordinate' => '7.8,9',
        'pengelola' => 'BWS SUMATERA V',
        'water_level' => 99,
    ],
];

try {
    $fetchCalls = 0;
    $result = sitaba_stations(
        static function () use (&$fetchCalls, $fixture): array { ++$fetchCalls; return $fixture; },
        $cachePath,
        $now,
    );
    sitaba_expect(count($result['stations']) === 2, 'hanya pos pengelola BWS Sumatera V dengan koordinat Sumbar diteruskan');
    sitaba_expect($result['stations'][0]['name'] === 'POS DUGA AIR BATANG BUNGUS', 'urutan daftar stabil berdasarkan nama pos');
    $kuranji = $result['stations'][1];
    sitaba_expect($kuranji['water_level'] === 1.14 && $kuranji['status'] === 'siaga 4', 'nilai asli dan label status sumber dipertahankan');
    sitaba_expect($kuranji['measurement_stale'] === true && $kuranji['measured_at'] === '2025-06-11T05:22:22+07:00', 'pengukuran historis ditandai tanpa memakai ambang sebagai peringatan');
    sitaba_expect($result['cache_stale'] === false && $fetchCalls === 1, 'hasil baru dikembalikan dan disimpan di cache file lokal');

    $cached = sitaba_stations(
        static function (): array { throw new RuntimeException('Cache seharusnya digunakan.'); },
        $cachePath,
        $now->modify('+1 minute'),
    );
    sitaba_expect($cached['cache_stale'] === false && count($cached['stations']) === 2, 'cache segar menghindari panggilan upstream');

    $fallback = sitaba_stations(
        static function (): array { throw new RuntimeException('SITABA offline'); },
        $cachePath,
        $now->modify('+10 minutes'),
    );
    sitaba_expect($fallback['cache_stale'] === true && count($fallback['stations']) === 2, 'kegagalan upstream memakai cache dengan penanda stale');

    try {
        sitaba_stations(
            static function (): array { throw new RuntimeException('SITABA offline'); },
            $temporaryDirectory . '/empty.json',
            $now,
        );
        throw new RuntimeException('Kegagalan tanpa cache ditutupi.');
    } catch (RuntimeException $error) {
        sitaba_expect($error->getMessage() === 'SITABA offline', 'tanpa cache, kegagalan upstream tidak diganti data contoh');
    }
} finally {
    if (is_file($cachePath)) @unlink($cachePath);
    if (is_dir($temporaryDirectory)) @rmdir($temporaryDirectory);
}
fwrite(STDOUT, "Tes SITABA selesai: $passes pemeriksaan lulus. Tidak ada koneksi database.\n");
