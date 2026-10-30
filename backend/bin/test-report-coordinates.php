<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/report_coordinates.php';

$cases = [
    ['alamat manual dan laporan lama tanpa titik', [], null, null],
    ['titik valid', ['latitude' => '-0.9471', 'longitude' => '100.3543'], -0.9471, 100.3543],
    ['koordinat parsial ditolak', ['latitude' => '-0.9'], null, null],
    ['koordinat di luar rentang ditolak', ['latitude' => '91', 'longitude' => '100'], null, null],
    ['koordinat non-finite ditolak', ['latitude' => 'NAN', 'longitude' => '100'], null, null],
];
$failed = false;
foreach ($cases as [$label, $input, $latitude, $longitude]) {
    $actual = parse_report_coordinates($input);
    $valid = $actual['latitude'] === $latitude && $actual['longitude'] === $longitude;
    $shouldHaveError = str_contains($label, 'ditolak');
    $valid = $valid && (($actual['errors'] !== []) === $shouldHaveError);
    fwrite($valid ? STDOUT : STDERR, ($valid ? 'PASS ' : 'FAIL ') . $label . "\n");
    $failed = $failed || !$valid;
}
exit($failed ? 1 : 0);
