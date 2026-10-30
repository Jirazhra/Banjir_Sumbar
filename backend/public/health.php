<?php
declare(strict_types=1);

require __DIR__ . '/_response.php';

json_response(200, [
    'success' => true,
    'service' => 'banjir-sumbar-api',
    'status' => 'ok',
]);
