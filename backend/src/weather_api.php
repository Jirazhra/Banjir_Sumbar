<?php
declare(strict_types=1);

const WEATHER_DEFAULT_CODE = '13.71.01.1001';
const WEATHER_CACHE_TTL_SECONDS = 21600; // 6 hours; BMKG refreshes twice daily.

final class WeatherLocationUnavailable extends RuntimeException {}

function weather_locations(): array
{
    static $locations;
    if (isset($locations)) return $locations;
    $path = dirname(__DIR__) . '/data/west-sumatra-weather-locations.json';
    $decoded = json_decode((string) file_get_contents($path), true);
    if (!is_array($decoded)) throw new RuntimeException('Daftar lokasi cuaca tidak valid.');
    $byCode = [];
    foreach ($decoded as $location) {
        if (!is_array($location) || !is_string($location['code'] ?? null) || !is_string($location['name'] ?? null)) {
            throw new RuntimeException('Entri daftar lokasi cuaca tidak valid.');
        }
        $code = $location['code'];
        if (isset($byCode[$code])) throw new RuntimeException('Kode lokasi cuaca duplikat: ' . $code);
        $parts = explode('.', $code);
        $expectedParent = count($parts) > 2 ? implode('.', array_slice($parts, 0, -1)) : null;
        $expectedLevel = match (count($parts)) {
            2 => in_array($location['level'] ?? null, ['city', 'regency'], true) ? $location['level'] : null,
            3 => 'district',
            4 => 'village',
            default => null,
        };
        if (!str_starts_with($code, '13.') || $expectedLevel === null
            || ($location['level'] ?? null) !== $expectedLevel
            || ($location['parent_code'] ?? null) !== $expectedParent) {
            throw new RuntimeException('Hierarki lokasi cuaca tidak valid: ' . $code);
        }
        $byCode[$code] = $location;
    }
    foreach ($byCode as $code => $location) {
        $parent = $location['parent_code'] ?? null;
        if ($parent === null) continue;
        $parentLocation = $byCode[$parent] ?? null;
        $expectedParentLevel = $location['level'] === 'district' ? ['city', 'regency'] : ['district'];
        if ($parentLocation === null || !in_array($parentLocation['level'] ?? null, $expectedParentLevel, true)) {
            throw new RuntimeException('Hubungan induk lokasi cuaca tidak valid: ' . $code);
        }
    }
    $locations = $decoded;
    return $locations;
}

function weather_location(string $code): ?array
{
    foreach (weather_locations() as $location) if (($location['code'] ?? null) === $code && ($location['level'] ?? null) === 'village') return $location;
    return null;
}

function weather_locations_for_parent(?string $parentCode): array
{
    return array_values(array_filter(weather_locations(), static fn(array $item): bool => ($item['parent_code'] ?? null) === $parentCode));
}

function weather_http_fetch(string $code): array
{
    $handle = curl_init('https://api.bmkg.go.id/publik/prakiraan-cuaca?adm4=' . rawurlencode($code));
    if ($handle === false) throw new RuntimeException('Tidak dapat menyiapkan koneksi BMKG.');
    // Do not inherit ambient HTTP_PROXY values: development shells may set a
    // dead or unrelated proxy. Set WEATHER_HTTP_PROXY explicitly when one is
    // required; the empty default makes cURL connect directly with TLS checks.
    $proxy = getenv('WEATHER_HTTP_PROXY');
    curl_setopt_array($handle, [CURLOPT_RETURNTRANSFER => true, CURLOPT_FOLLOWLOCATION => false, CURLOPT_CONNECTTIMEOUT => 4, CURLOPT_TIMEOUT => 8, CURLOPT_SSL_VERIFYPEER => true, CURLOPT_PROXY => $proxy === false ? '' : $proxy, CURLOPT_HTTPHEADER => ['Accept: application/json']]);
    $body = curl_exec($handle);
    $status = (int) curl_getinfo($handle, CURLINFO_RESPONSE_CODE);
    $error = curl_error($handle);
    curl_close($handle);
    if ($status === 404) throw new WeatherLocationUnavailable('BMKG tidak menyediakan prakiraan untuk kode wilayah ini.');
    if (!is_string($body) || $status !== 200) throw new RuntimeException('BMKG tidak dapat dihubungi (HTTP ' . $status . '). ' . $error);
    $decoded = json_decode($body, true);
    if (!is_array($decoded)) throw new RuntimeException('Respons BMKG bukan JSON valid.');
    return $decoded;
}

function weather_normalize_response(array $source, array $place, DateTimeImmutable $now): array
{
    if (!is_array($source['lokasi'] ?? null) || !is_array($source['data'] ?? null)) throw new UnexpectedValueException('Struktur BMKG tidak sesuai.');
    $slots = [];
    $analysisDate = null;
    foreach ($source['data'] as $day) {
        foreach (($day['cuaca'] ?? []) as $group) {
            // The live BMKG response groups forecast slots inside a per-day
            // list. Accept a flat slot too, so normalized fixtures and older
            // payload variants use the same validation path.
            $groupSlots = is_array($group) && is_string($group['local_datetime'] ?? null)
                ? [$group]
                : (is_array($group) ? $group : []);
            foreach ($groupSlots as $slot) {
                if (!is_array($slot) || !is_string($slot['local_datetime'] ?? null) || !is_string($slot['weather_desc'] ?? null) || !is_numeric($slot['t'] ?? null)) continue;
                try { $validAt = new DateTimeImmutable($slot['local_datetime'], new DateTimeZone('Asia/Jakarta')); } catch (Throwable) { continue; }
                if ($validAt <= $now) continue;
                if (!is_string($slot['analysis_date'] ?? null)) continue;
                $analysisDate = $slot['analysis_date'];
                $slots[] = [
                    'local_datetime' => $validAt->format('Y-m-d\TH:i:sP'),
                    'weather' => isset($slot['weather']) && is_numeric($slot['weather']) ? (int)$slot['weather'] : null,
                    'weather_desc' => $slot['weather_desc'], 't' => (float)$slot['t'],
                    'hu' => isset($slot['hu']) && is_numeric($slot['hu']) ? (float)$slot['hu'] : null,
                    'ws' => isset($slot['ws']) && is_numeric($slot['ws']) ? (float)$slot['ws'] : null,
                    'wd' => is_string($slot['wd'] ?? null) ? $slot['wd'] : null,
                    'tcc' => isset($slot['tcc']) && is_numeric($slot['tcc']) ? (float)$slot['tcc'] : null,
                    'vs_text' => is_string($slot['vs_text'] ?? null) ? $slot['vs_text'] : null,
                ];
            }
        }
    }
    if ($slots === [] || $analysisDate === null) throw new UnexpectedValueException('Tidak ada slot prakiraan mendatang yang dapat digunakan.');
    $sourceLocation = $source['lokasi'];
    if (($sourceLocation['adm4'] ?? $place['code']) !== $place['code'] || ($sourceLocation['provinsi'] ?? '') !== 'Sumatera Barat') throw new UnexpectedValueException('Lokasi dari BMKG tidak cocok dengan pilihan.');
    return ['location' => $place, 'source_published_at' => (new DateTimeImmutable($analysisDate, new DateTimeZone('UTC')))->format(DateTimeInterface::ATOM), 'forecasts' => $slots];
}

function weather_forecast(string $code, ?callable $fetch = null, ?string $cacheDirectory = null, ?DateTimeImmutable $now = null): array
{
    $place = weather_location($code);
    if ($place === null) throw new InvalidArgumentException('Kode lokasi tidak diizinkan.');
    $now ??= new DateTimeImmutable('now', new DateTimeZone('UTC'));
    $cacheDirectory ??= dirname(__DIR__) . '/storage/weather-cache';
    if (!is_dir($cacheDirectory) && !mkdir($cacheDirectory, 0770, true) && !is_dir($cacheDirectory)) throw new RuntimeException('Cache cuaca tidak dapat dibuat.');
    $cachePath = $cacheDirectory . '/' . hash('sha256', $code) . '.json';
    $lock = fopen($cachePath . '.lock', 'c');
    if ($lock === false) throw new RuntimeException('Cache cuaca tidak dapat dikunci.');
    try {
        if (!flock($lock, LOCK_EX)) throw new RuntimeException('Cache cuaca sedang diproses.');
        $cache = is_file($cachePath) ? json_decode((string) file_get_contents($cachePath), true) : null;
        if (is_array($cache) && strtotime((string)($cache['expires_at'] ?? '')) > $now->getTimestamp()) return $cache['response'];
        try {
            $raw = ($fetch ?? 'weather_http_fetch')($code);
            $response = weather_normalize_response($raw, $place, $now);
            $response['fetched_at'] = $now->format(DateTimeInterface::ATOM);
            $response['stale'] = false;
            $entry = ['expires_at' => $now->modify('+' . WEATHER_CACHE_TTL_SECONDS . ' seconds')->format(DateTimeInterface::ATOM), 'response' => $response];
            $temporaryPath = $cachePath . '.' . bin2hex(random_bytes(6)) . '.tmp';
            if (file_put_contents($temporaryPath, json_encode($entry, JSON_THROW_ON_ERROR | JSON_UNESCAPED_UNICODE), LOCK_EX) === false || !rename($temporaryPath, $cachePath)) throw new RuntimeException('Cache cuaca gagal disimpan.');
            return $response;
        } catch (WeatherLocationUnavailable $error) {
            throw $error;
        } catch (Throwable $error) {
            if (is_array($cache['response'] ?? null)) {
                $stale = $cache['response'];
                $stale['forecasts'] = array_values(array_filter($stale['forecasts'] ?? [], static fn(array $slot): bool => strtotime((string)($slot['local_datetime'] ?? '')) > $now->getTimestamp()));
                if ($stale['forecasts'] !== []) { $stale['stale'] = true; return $stale; }
            }
            throw $error;
        }
    } finally { flock($lock, LOCK_UN); fclose($lock); }
}
