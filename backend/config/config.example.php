<?php
declare(strict_types=1);

// Copy this file to config.local.php and fill in local MySQL settings.
return [
    // Generate 32 random bytes and keep this secret outside the database.
    'volunteer_encryption_key' => 'replace_with_64_lowercase_hex_characters',
    'database' => [
        'host' => '127.0.0.1',
        'port' => 3306,
        'name' => 'your_database_name',
        'username' => 'your_database_user',
        'password' => '',
    ],
];
