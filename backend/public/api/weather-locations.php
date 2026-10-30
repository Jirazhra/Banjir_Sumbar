<?php
declare(strict_types=1);
require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/weather_api.php';
if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') { header('Allow: GET, OPTIONS'); json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']); }
$parent = isset($_GET['parent_code']) && is_string($_GET['parent_code']) ? $_GET['parent_code'] : null;
$code = isset($_GET['code']) && is_string($_GET['code']) ? $_GET['code'] : null;
if ($code !== null) {
    $byCode = array_column(weather_locations(), null, 'code');
    if (!isset($byCode[$code])) json_response(404, ['success' => false, 'message' => 'Lokasi tidak ditemukan.']);
    $chain = [];
    $cursor = $byCode[$code];
    while ($cursor !== null) { array_unshift($chain, $cursor); $parentCode = $cursor['parent_code'] ?? null; $cursor = $parentCode === null ? null : ($byCode[$parentCode] ?? null); }
    json_response(200, ['success' => true, 'hierarchy' => $chain]);
}
if ($parent !== null && $parent !== '' && !in_array($parent, array_column(weather_locations(), 'code'), true)) json_response(422, ['success' => false, 'message' => 'Kode wilayah induk tidak diizinkan.']);
$items = weather_locations_for_parent($parent === '' ? null : $parent);
json_response(200, ['success' => true, 'locations' => $items]);
