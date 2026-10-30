<?php
declare(strict_types=1);

require dirname(__DIR__, 2) . '/_response.php';
require dirname(__DIR__, 3) . '/src/database.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
    json_response(413, ['success' => false, 'message' => 'Permintaan login terlalu besar.']);
}
if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
    json_response(415, ['success' => false, 'message' => 'Content-Type harus application/json.']);
}
$payload = json_decode((string) file_get_contents('php://input'), true);
$email = is_array($payload) ? strtolower(trim((string) ($payload['email'] ?? ''))) : '';
$password = is_array($payload) && is_string($payload['password'] ?? null) ? $payload['password'] : '';
if (!filter_var($email, FILTER_VALIDATE_EMAIL) || strlen($email) > 255 || $password === '' || strlen($password) > 1024) {
    json_response(422, ['success' => false, 'message' => 'Masukkan email dan password yang valid.']);
}

function login_bucket_keys(string $email): array
{
    $ip = (string) ($_SERVER['REMOTE_ADDR'] ?? 'unknown');
    return [hash('sha256', 'ip:' . $ip), hash('sha256', 'email:' . $email)];
}

function update_login_attempts(PDO $pdo, array $keys, string $mode): bool
{
    $now = new DateTimeImmutable('now', new DateTimeZone('UTC'));
    $pdo->beginTransaction();
    foreach ($keys as $key) {
        $insert = $pdo->prepare('INSERT IGNORE INTO admin_login_attempts (bucket_hash, attempt_count, window_started_at) VALUES (:bucket_hash, 0, UTC_TIMESTAMP())');
        $insert->execute([':bucket_hash' => $key]);
    }
    $placeholders = implode(',', array_fill(0, count($keys), '?'));
    $select = $pdo->prepare("SELECT bucket_hash, attempt_count, window_started_at, blocked_until FROM admin_login_attempts WHERE bucket_hash IN ($placeholders) FOR UPDATE");
    $select->execute($keys);
    $rows = $select->fetchAll();
    foreach ($rows as $row) {
        if ($row['blocked_until'] !== null && new DateTimeImmutable((string) $row['blocked_until'], new DateTimeZone('UTC')) > $now) {
            $pdo->commit();
            return true;
        }
    }
    foreach ($rows as $row) {
        $started = new DateTimeImmutable((string) $row['window_started_at'], new DateTimeZone('UTC'));
        $expired = $started < $now->sub(new DateInterval('PT15M'));
        if ($mode === 'failed') {
            $count = ($expired ? 0 : (int) $row['attempt_count']) + 1;
            $window = $expired ? $now : $started;
            $blocked = $count >= 5 ? $now->add(new DateInterval('PT15M'))->format('Y-m-d H:i:s') : null;
            $update = $pdo->prepare('UPDATE admin_login_attempts SET attempt_count = :attempt_count, window_started_at = :window_started_at, blocked_until = :blocked_until WHERE bucket_hash = :bucket_hash');
            $update->execute([
                ':attempt_count' => $count,
                ':window_started_at' => $window->format('Y-m-d H:i:s'),
                ':blocked_until' => $blocked,
                ':bucket_hash' => $row['bucket_hash'],
            ]);
        } elseif ($mode === 'clear') {
            $reset = $pdo->prepare('DELETE FROM admin_login_attempts WHERE bucket_hash = :bucket_hash');
            $reset->execute([':bucket_hash' => $row['bucket_hash']]);
        } elseif ($expired) {
            $reset = $pdo->prepare('UPDATE admin_login_attempts SET attempt_count = 0, window_started_at = :window_started_at, blocked_until = NULL WHERE bucket_hash = :bucket_hash');
            $reset->execute([
                ':window_started_at' => $now->format('Y-m-d H:i:s'),
                ':bucket_hash' => $row['bucket_hash'],
            ]);
        }
    }
    $pdo->commit();
    return false;
}

try {
    $pdo = database_connection();
    $pdo->exec('DELETE FROM admin_login_attempts WHERE window_started_at < UTC_TIMESTAMP() - INTERVAL 1 DAY');
    $keys = login_bucket_keys($email);
    if (update_login_attempts($pdo, $keys, 'check')) {
        json_response(429, ['success' => false, 'message' => 'Terlalu banyak percobaan login. Coba lagi dalam 15 menit.']);
    }
    $statement = $pdo->prepare('SELECT id, email, display_name, password_hash FROM admins WHERE email = :email AND is_active = 1 LIMIT 1');
    $statement->execute([':email' => $email]);
    $admin = $statement->fetch();
    $valid = is_array($admin) && password_verify($password, (string) $admin['password_hash']);
    if (!$valid) {
        update_login_attempts($pdo, $keys, 'failed');
        json_response(401, ['success' => false, 'message' => 'Email atau password admin tidak benar.']);
    }
    update_login_attempts($pdo, $keys, 'clear');

    $token = bin2hex(random_bytes(32));
    $now = new DateTimeImmutable('now', new DateTimeZone('UTC'));
    $expiresAt = $now->add(new DateInterval('PT12H'));
    $pdo->beginTransaction();
    $pdo->prepare('DELETE FROM admin_sessions WHERE expires_at <= UTC_TIMESTAMP() OR revoked_at IS NOT NULL')->execute();
    $session = $pdo->prepare('INSERT INTO admin_sessions (token_hash, admin_id, created_at, expires_at) VALUES (:token_hash, :admin_id, :created_at, :expires_at)');
    $session->execute([
        ':token_hash' => hash('sha256', $token),
        ':admin_id' => (int) $admin['id'],
        ':created_at' => $now->format('Y-m-d H:i:s'),
        ':expires_at' => $expiresAt->format('Y-m-d H:i:s'),
    ]);
    $pdo->commit();
    unset($password);
    json_response(200, [
        'success' => true,
        'token_type' => 'Bearer',
        'access_token' => $token,
        'expires_at' => $expiresAt->format('Y-m-d\\TH:i:s\\Z'),
        'admin' => ['id' => (int) $admin['id'], 'email' => (string) $admin['email'], 'display_name' => (string) $admin['display_name']],
    ]);
} catch (Throwable $error) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) $pdo->rollBack();
    unset($password);
    json_response(500, ['success' => false, 'message' => 'Login admin sedang tidak tersedia.']);
}
