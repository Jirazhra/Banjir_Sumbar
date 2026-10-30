<?php
declare(strict_types=1);

require_once __DIR__ . '/monitoring_api.php';

function alert_id_valid(mixed $id): bool
{
    return is_string($id) && preg_match('/^alert-[a-f0-9]{24}$/D', $id) === 1;
}

function alert_validate(array $payload): array
{
    $errors = [];
    $allowed = ['title', 'message', 'region_name', 'station_id', 'source_name', 'status', 'is_active'];
    foreach (array_diff(array_keys($payload), $allowed) as $unknown) {
        $errors[(string) $unknown] = 'Field ini tidak dikenal atau ditentukan server.';
    }
    $title = monitoring_text($payload, 'title', 180);
    $message = monitoring_text($payload, 'message', 10000);
    $region = monitoring_text($payload, 'region_name', 180, false);
    $source = monitoring_text($payload, 'source_name', 180);
    $station = $payload['station_id'] ?? null;
    if ($station === '') $station = null;
    if ($station !== null && (!is_string($station) || preg_match('/^[A-Za-z0-9_-]{1,64}$/D', $station) !== 1)) {
        $errors['station_id'] = 'Pos terkait tidak valid.';
    }
    if ($title === null) $errors['title'] = 'Judul wajib diisi (maksimal 180 karakter).';
    if ($message === null) $errors['message'] = 'Pesan wajib diisi (maksimal 10000 karakter).';
    if ($region === '') $region = null;
    if ($source === null) $errors['source_name'] = 'Sumber informasi wajib diisi (maksimal 180 karakter).';
    $status = $payload['status'] ?? null;
    if (!is_string($status) || !in_array($status, ['draft', 'published'], true)) $errors['status'] = 'Status harus draft atau published.';
    $active = $payload['is_active'] ?? null;
    if (!is_bool($active)) $errors['is_active'] = 'Status aktif harus berupa boolean.';
    return ['errors' => $errors, 'values' => [
        'title' => $title,
        'message' => $message,
        'region_name' => $region,
        'station_id' => $station,
        'source_name' => $source,
        'status' => $status,
        'is_active' => $active,
    ]];
}

function alert_payload(array $row): array
{
    $toWib = static function (mixed $value): ?string {
        if (!is_string($value) || $value === '') return null;
        $date = DateTimeImmutable::createFromFormat('!Y-m-d H:i:s', $value, new DateTimeZone('UTC'));
        return $date === false ? null : $date->setTimezone(new DateTimeZone('Asia/Jakarta'))->format('Y-m-d\\TH:i:sP');
    };
    return [
        'id' => (string) $row['id'],
        'title' => (string) $row['title'],
        'message' => (string) $row['message'],
        'region_name' => $row['region_name'] === null ? null : (string) $row['region_name'],
        'station_id' => $row['station_id'] === null ? null : (string) $row['station_id'],
        'station_name' => $row['station_name'] === null ? null : (string) $row['station_name'],
        'station_area' => $row['station_area'] === null ? null : (string) $row['station_area'],
        'source_name' => (string) $row['source_name'],
        'status' => (string) $row['status'],
        'is_active' => (bool) $row['is_active'],
        'published_at' => $toWib($row['published_at']),
        'updated_at' => $toWib($row['updated_at']),
    ];
}

function alert_select_sql(string $where = ''): string
{
    return 'SELECT a.id, a.title, a.message, a.region_name, a.station_id, a.source_name, a.status, a.is_active, a.published_at, a.updated_at, s.name AS station_name, s.area AS station_area FROM alert_announcements a LEFT JOIN monitoring_stations s ON s.id = a.station_id ' . $where;
}

function alert_log_failure(string $operation, Throwable $error): void
{
    error_log(sprintf('[alerts.%s] %s: %s at %s:%d', $operation, get_class($error), $error->getMessage(), $error->getFile(), $error->getLine()));
}
