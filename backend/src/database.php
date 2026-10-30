<?php
declare(strict_types=1);

function database_connection(): PDO
{
    $configPath = dirname(__DIR__) . '/config/config.local.php';
    if (!is_file($configPath)) {
        throw new RuntimeException('Local database configuration is missing.');
    }

    $config = require $configPath;
    $database = $config['database'] ?? [];
    $host = (string) ($database['host'] ?? '127.0.0.1');
    $port = (int) ($database['port'] ?? 3306);
    $name = (string) ($database['name'] ?? '');
    $username = (string) ($database['username'] ?? '');
    $password = (string) ($database['password'] ?? '');

    $dsn = sprintf('mysql:host=%s;port=%d;dbname=%s;charset=utf8mb4', $host, $port, $name);

    $connection = new PDO($dsn, $username, $password, [
        PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION,
        PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
        PDO::ATTR_EMULATE_PREPARES => false,
    ]);

    // Keep DATETIME defaults and all backend timestamp handling in UTC.
    $connection->exec("SET time_zone = '+00:00'");

    return $connection;
}
