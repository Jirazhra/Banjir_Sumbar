<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/weather_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']); }
$code = $_GET['code'] ?? '';
if (!is_string($code)) json_response(422, ['success' => false, 'message' => 'Kode lokasi tidak valid.']);
try { json_response(200, ['success' => true] + weather_forecast($code)); }
catch (InvalidArgumentException $error) { json_response(422, ['success' => false, 'message' => $error->getMessage()]); }
catch (WeatherLocationUnavailable $error) { json_response(404, ['success' => false, 'message' => 'BMKG belum menyediakan prakiraan untuk desa/kelurahan yang dipilih.']); }
catch (Throwable $error) {
    error_log('[weather-forecast] code=' . $code . ' failure=' . $error::class . ': ' . $error->getMessage());
    json_response(502, ['success' => false, 'message' => 'Prakiraan BMKG belum dapat dimuat. Coba lagi beberapa saat.']);
}
