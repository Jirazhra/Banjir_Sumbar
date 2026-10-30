<?php
declare(strict_types=1);

require_once __DIR__ . '/database.php';

function bearer_token(): ?string
{
    $header = (string) ($_SERVER['HTTP_AUTHORIZATION'] ?? '');
    if ($header === '' && function_exists('getallheaders')) {
        $headers = getallheaders();
        $header = (string) ($headers['Authorization'] ?? $headers['authorization'] ?? '');
    }
    return preg_match('/^Bearer ([a-f0-9]{64})$/iD', $header, $matches) === 1
        ? strtolower($matches[1])
        : null;
}

/** @return array{ id: int, email: string, display_name: string, token_hash: string, expires_at: string } */
function require_admin(): array
{
    $token = bearer_token();
    if ($token === null) {
        json_response(401, ['success' => false, 'message' => 'Autentikasi admin diperlukan.']);
    }

    try {
        $statement = database_connection()->prepare(
            'SELECT a.id, a.email, a.display_name, s.token_hash, s.expires_at '
            . 'FROM admin_sessions s JOIN admins a ON a.id = s.admin_id '
            . 'WHERE s.token_hash = :token_hash AND s.revoked_at IS NULL '
            . 'AND s.expires_at > UTC_TIMESTAMP() AND a.is_active = 1 LIMIT 1'
        );
        $statement->execute([':token_hash' => hash('sha256', $token)]);
        $admin = $statement->fetch();
        if (!is_array($admin)) {
            json_response(401, ['success' => false, 'message' => 'Sesi admin tidak valid atau sudah berakhir.']);
        }
        return $admin;
    } catch (Throwable $error) {
        json_response(500, ['success' => false, 'message' => 'Autentikasi admin sedang tidak tersedia.']);
    }
}

/** @return array{ id: int, email: string, display_name: string, token_hash: string, expires_at: string } */
function require_volunteer_manager(): array
{
    $admin = require_admin();
    try {
        $statement = database_connection()->prepare(
            'SELECT 1 FROM admin_permissions '
            . 'WHERE admin_id = :admin_id AND permission_key = :permission LIMIT 1'
        );
        $statement->execute([
            ':admin_id' => (int) $admin['id'],
            ':permission' => 'volunteer.manage',
        ]);
        if ($statement->fetchColumn() === false) {
            json_response(403, ['success' => false, 'message' => 'Kewenangan pengelolaan Volunteer diperlukan.']);
        }
        return $admin;
    } catch (Throwable $error) {
        json_response(500, ['success' => false, 'message' => 'Pemeriksaan kewenangan Volunteer gagal.']);
    }
}

function admin_public_payload(array $admin): array
{
    return [
        'id' => (int) $admin['id'],
        'email' => (string) $admin['email'],
        'display_name' => (string) $admin['display_name'],
    ];
}
