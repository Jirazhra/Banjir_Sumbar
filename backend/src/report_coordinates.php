<?php
declare(strict_types=1);

/** @return array{latitude:?float, longitude:?float, errors:array<string,string>} */
function parse_report_coordinates(array $input): array
{
    $hasLatitude = array_key_exists('latitude', $input) && trim((string) $input['latitude']) !== '';
    $hasLongitude = array_key_exists('longitude', $input) && trim((string) $input['longitude']) !== '';
    if ($hasLatitude !== $hasLongitude) {
        $message = 'Latitude dan longitude harus diisi bersama.';
        return ['latitude' => null, 'longitude' => null, 'errors' => ['latitude' => $message, 'longitude' => $message]];
    }
    if (!$hasLatitude) return ['latitude' => null, 'longitude' => null, 'errors' => []];

    $latitude = trim((string) $input['latitude']);
    $longitude = trim((string) $input['longitude']);
    if (!is_numeric($latitude) || !is_numeric($longitude)
        || !is_finite((float) $latitude) || !is_finite((float) $longitude)
        || (float) $latitude < -90 || (float) $latitude > 90
        || (float) $longitude < -180 || (float) $longitude > 180) {
        $message = 'Koordinat harus berupa angka latitude -90..90 dan longitude -180..180.';
        return ['latitude' => null, 'longitude' => null, 'errors' => ['latitude' => $message, 'longitude' => $message]];
    }
    return ['latitude' => (float) $latitude, 'longitude' => (float) $longitude, 'errors' => []];
}
