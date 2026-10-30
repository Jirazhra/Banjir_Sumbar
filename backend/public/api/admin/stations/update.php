<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/monitoring_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
require_admin();
$payload = monitoring_read_json();
$id = $payload['id'] ?? null;
if (!is_string($id) || preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $id) !== 1) monitoring_error(422, 'ID pos tidak valid.', ['id' => 'ID pos wajib diisi.']);
try {
    $pdo = database_connection();
    $existingQuery = $pdo->prepare('SELECT threshold_waspada_cm, threshold_siaga_cm, threshold_bahaya_cm, water_level_reference, water_level_reference_source, water_level_reference_verified_at, threshold_source_name FROM monitoring_stations WHERE id = :id LIMIT 1');
    $existingQuery->execute([':id' => $id]);
    $existing = $existingQuery->fetch(PDO::FETCH_ASSOC);
    if (!is_array($existing)) json_response(404, ['success' => false, 'message' => 'Pos tidak ditemukan.']);

    $submittedKeys = array_keys($payload);
    // Update requests may omit threshold provenance and values to retain the
    // stored configuration. Explicit nulls remain meaningful (clear/delete).
    foreach ([
        'threshold_waspada_cm', 'threshold_siaga_cm', 'threshold_bahaya_cm',
        'threshold_source_name', 'water_level_reference',
        'water_level_reference_source', 'water_level_reference_verified_at',
    ] as $optionalField) {
        if (!array_key_exists($optionalField, $payload)) $payload[$optionalField] = $existing[$optionalField] ?? null;
    }

    $thresholdKeys = ['threshold_waspada_cm', 'threshold_siaga_cm', 'threshold_bahaya_cm'];
    $hasExistingThresholds = true;
    $thresholdsUnchanged = true;
    foreach ($thresholdKeys as $key) {
        $oldValue = $existing[$key] ?? null;
        $newValue = monitoring_decimal($payload[$key] ?? null, 2, true);
        if ($oldValue === null || $newValue === null) {
            $hasExistingThresholds = false;
            $thresholdsUnchanged = false;
            continue;
        }
        if (number_format((float) $oldValue, 2, '.', '') !== number_format((float) $newValue, 2, '.', '')) $thresholdsUnchanged = false;
    }
    $existingReferenceComplete = trim((string) ($existing['water_level_reference'] ?? '')) !== ''
        && trim((string) ($existing['water_level_reference_source'] ?? '')) !== ''
        && $existing['water_level_reference_verified_at'] !== null;
    $existingThresholdSource = trim((string) ($existing['threshold_source_name'] ?? '')) !== '';
    $configurationKeys = [
        'threshold_waspada_cm', 'threshold_siaga_cm', 'threshold_bahaya_cm',
        'threshold_source_name', 'water_level_reference',
        'water_level_reference_source', 'water_level_reference_verified_at',
    ];
    $configurationOmitted = array_intersect($configurationKeys, $submittedKeys) === [];
    $referenceKeys = ['water_level_reference', 'water_level_reference_source', 'water_level_reference_verified_at'];
    $referenceOmitted = array_intersect($referenceKeys, $submittedKeys) === [];
    $allowUnverifiedLegacyThresholds = $hasExistingThresholds && $thresholdsUnchanged
        && (!$existingReferenceComplete || !$existingThresholdSource)
        && $configurationOmitted;
    $preserveLegacyReference = !$existingReferenceComplete && $referenceOmitted;

    [$errors, $station] = monitoring_validate_station($payload, $allowUnverifiedLegacyThresholds, $preserveLegacyReference);
    if (!is_bool($payload['is_active'] ?? true)) $errors['is_active'] = 'is_active harus berupa boolean.';
    foreach (['created_at', 'updated_at', 'latest_water_level', 'latest_rainfall', 'status'] as $reserved) {
        if (array_key_exists($reserved, $payload)) $errors[$reserved] = 'Field ini ditentukan oleh server.';
    }
    if ($errors !== []) monitoring_error(422, 'Validasi data pos gagal.', $errors);

    $values = $station + ['is_active' => ($payload['is_active'] ?? true) ? 1 : 0, 'id' => $id];
    $update = $pdo->prepare('UPDATE monitoring_stations SET name=:name,area=:area,street_name=:street_name,station_type=:station_type,latitude=:latitude,longitude=:longitude,source_name=:source_name,water_level_reference=:water_level_reference,water_level_reference_source=:water_level_reference_source,water_level_reference_verified_at=:water_level_reference_verified_at,threshold_waspada_cm=:threshold_waspada_cm,threshold_siaga_cm=:threshold_siaga_cm,threshold_bahaya_cm=:threshold_bahaya_cm,threshold_source_name=:threshold_source_name,measurement_stale_after_minutes=:measurement_stale_after_minutes,is_active=:is_active WHERE id=:id');
    $update->execute($values);
    if ($update->rowCount() === 0) {
        // An unchanged rowCount is valid; the row was checked before validation.
    }
    json_response(200, ['success' => true, 'station' => ['id' => $id, 'is_active' => (bool) ($payload['is_active'] ?? true)]]);
} catch (Throwable $error) {
    json_response(500, ['success' => false, 'message' => 'Pos gagal diperbarui.']);
}
