<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/monitoring_api.php';

$isRainfall = false;
require dirname(__DIR__, 3) . '/src/record_measurement_endpoint.php';

