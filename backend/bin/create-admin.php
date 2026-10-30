<?php
declare(strict_types=1);

require dirname(__DIR__) . '/src/database.php';

$options = getopt('', ['email:', 'name:']);
$email = strtolower(trim((string) ($options['email'] ?? '')));
$name = trim((string) ($options['name'] ?? ''));
if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 255 || $name === '' || mb_strlen($name, 'UTF-8') > 120) {
    fwrite(STDERR, "Pemakaian: php backend/bin/create-admin.php --email admin@example.com --name \"Nama Admin\"\nPassword dibaca dari stdin, bukan argumen command line.\n");
    exit(2);
}

$password = fgets(STDIN);
$password = is_string($password) ? rtrim($password, "\r\n") : '';
if (mb_strlen($password, 'UTF-8') < 12 || strlen($password) > 1024) {
    fwrite(STDERR, "Password harus minimal 12 karakter dan maksimal 1024 byte.\n");
    exit(2);
}

try {
    $pdo = database_connection();
    $statement = $pdo->prepare('INSERT INTO admins (email, display_name, password_hash, is_active) VALUES (:email, :display_name, :password_hash, 1)');
    $statement->execute([
        ':email' => $email,
        ':display_name' => $name,
        ':password_hash' => password_hash($password, PASSWORD_DEFAULT),
    ]);
    unset($password);
    fwrite(STDOUT, "Akun admin berhasil dibuat. Password tidak ditampilkan.\n");
} catch (PDOException $error) {
    unset($password);
    if ($error->getCode() === '23000') {
        fwrite(STDERR, "Email admin sudah terdaftar.\n");
    } else {
        fwrite(STDERR, "Akun admin gagal dibuat karena layanan database tidak tersedia.\n");
    }
    exit(1);
}
