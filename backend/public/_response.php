<?php
declare(strict_types=1);

$requestOrigin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowedOrigins = [
    'http://127.0.0.1:5000',
    'http://localhost:5000',
];
function is_local_flutter_origin(string $origin): bool
{
    if (PHP_SAPI !== 'cli-server') {
        return false;
    }

    try {
        $parts = parse_url($origin);
    } catch (ValueError $error) {
        return false;
    }
    if (!is_array($parts) || strtolower((string) ($parts['scheme'] ?? '')) !== 'http') {
        return false;
    }
    if (isset($parts['user']) || isset($parts['pass']) || isset($parts['path']) || isset($parts['query']) || isset($parts['fragment'])) {
        return false;
    }

    $host = strtolower(trim((string) ($parts['host'] ?? ''), '[]'));
    if (!in_array($host, ['localhost', '127.0.0.1', '::1'], true)) {
        return false;
    }
    if (isset($parts['port']) && ($parts['port'] < 1 || $parts['port'] > 65535)) {
        return false;
    }

    $formattedHost = $host === '::1' ? '[::1]' : $host;
    $port = isset($parts['port']) && $parts['port'] !== 80 ? ':' . $parts['port'] : '';
    return strcasecmp('http://' . $formattedHost . $port, $origin) === 0;
}

if (in_array($requestOrigin, $allowedOrigins, true) || is_local_flutter_origin($requestOrigin)) {
    header('Access-Control-Allow-Origin: ' . $requestOrigin);
    header('Vary: Origin');
    header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
    header('Access-Control-Allow-Headers: Content-Type, Authorization');
    header('Access-Control-Max-Age: 600');
}

function json_response(int $statusCode, array $payload): never
{
    http_response_code($statusCode);
    header('Content-Type: application/json; charset=utf-8');
    header('Cache-Control: no-store');
    echo json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
    exit;
}
