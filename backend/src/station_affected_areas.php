<?php
declare(strict_types=1);

require_once __DIR__ . '/monitoring_api.php';

function affected_area_payload(PDO $pdo, array $row): array
{
    return [
        'id' => (int) $row['id'],
        'station_id' => (string) $row['station_id'],
        'area_name' => (string) $row['area_name'],
        'condition_description' => (string) $row['condition_description'],
        'source_name' => (string) $row['source_name'],
        'updated_at' => monitoring_public_datetime((string) $row['updated_at']),
    ];
}

function affected_area_input(array $payload): array
{
    $errors = [];
    $areaName = monitoring_text($payload, 'area_name', 180);
    $description = monitoring_text($payload, 'condition_description', 4000);
    $source = monitoring_text($payload, 'source_name', 180);
    if ($areaName === null) $errors['area_name'] = 'Nama wilayah wajib diisi (maksimal 180 karakter).';
    if ($description === null) $errors['condition_description'] = 'Keterangan kondisi wajib diisi (maksimal 4000 karakter).';
    if ($source === null) $errors['source_name'] = 'Sumber informasi wajib diisi (maksimal 180 karakter).';
    return [$errors, ['area_name' => $areaName, 'condition_description' => $description, 'source_name' => $source]];
}

function affected_area_station_id(mixed $id): ?string
{
    return is_string($id) && preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $id) === 1 ? $id : null;
}

function affected_area_list(PDO $pdo, string $stationId): array
{
    $query = $pdo->prepare('SELECT id, station_id, area_name, condition_description, source_name, updated_at FROM station_affected_areas WHERE station_id = :station_id ORDER BY updated_at DESC, id DESC');
    $query->execute([':station_id' => $stationId]);
    return array_map(static fn(array $row): array => affected_area_payload($pdo, $row), $query->fetchAll(PDO::FETCH_ASSOC));
}
