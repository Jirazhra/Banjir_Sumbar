<?php
declare(strict_types=1);

require dirname(__DIR__, 3) . '/_response.php';
require dirname(__DIR__, 4) . '/src/admin_auth.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'POST') {
    header('Allow: POST, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode POST.']);
}
$admin = require_admin();
if ((int) ($_SERVER['CONTENT_LENGTH'] ?? 0) > 8192) {
    json_response(413, ['success' => false, 'message' => 'Permintaan perubahan status terlalu besar.']);
}
if (!str_starts_with(strtolower((string) ($_SERVER['CONTENT_TYPE'] ?? '')), 'application/json')) {
    json_response(415, ['success' => false, 'message' => 'Content-Type harus application/json.']);
}
$payload = json_decode((string) file_get_contents('php://input'), true);
$errors = [];
$id = is_array($payload) && is_string($payload['report_id'] ?? null) ? trim($payload['report_id']) : '';
$status = is_array($payload) && is_string($payload['status'] ?? null) ? $payload['status'] : '';
$reason = is_array($payload) && is_string($payload['rejection_reason'] ?? null) ? trim($payload['rejection_reason']) : '';
if ($id === '' || strlen($id) > 64 || preg_match('/^[A-Za-z0-9_-]+$/D', $id) !== 1) {
    $errors['report_id'] = 'ID laporan tidak valid.';
}
if (!in_array($status, ['terverifikasi', 'ditolak'], true)) {
    $errors['status'] = 'Status hanya dapat diubah menjadi terverifikasi atau ditolak.';
}
if ($status === 'ditolak' && mb_strlen($reason, 'UTF-8') < 5) {
    $errors['rejection_reason'] = 'Alasan penolakan wajib diisi minimal 5 karakter.';
} elseif ($status === 'ditolak' && mb_strlen($reason, 'UTF-8') > 500) {
    $errors['rejection_reason'] = 'Alasan penolakan maksimal 500 karakter.';
}
if ($status === 'terverifikasi' && $reason !== '') {
    $errors['rejection_reason'] = 'Alasan penolakan hanya diisi saat menolak laporan.';
}
if (is_array($payload) && (array_key_exists('processed_by_admin_id', $payload) || array_key_exists('processed_at', $payload) || array_key_exists('admin_id', $payload))) {
    $errors['admin_audit'] = 'Metadata pemrosesan ditentukan oleh server.';
}
if ($errors !== []) {
    json_response(422, ['success' => false, 'message' => 'Perubahan status tidak valid.', 'errors' => $errors]);
}

try {
    $pdo = database_connection();
    $pdo->beginTransaction();
    $select = $pdo->prepare('SELECT status FROM reports WHERE id = :id FOR UPDATE');
    $select->execute([':id' => $id]);
    $currentStatus = $select->fetchColumn();
    if ($currentStatus === false) {
        $pdo->rollBack();
        json_response(404, ['success' => false, 'message' => 'Laporan tidak ditemukan.']);
    }
    if ($currentStatus !== 'menunggu') {
        $pdo->rollBack();
        json_response(409, ['success' => false, 'message' => 'Laporan ini sudah diproses.']);
    }
    $update = $pdo->prepare(
        'UPDATE reports SET status = :status, processed_by_admin_id = :admin_id, '
        . 'processed_at = UTC_TIMESTAMP(), rejection_reason = :reason '
        . 'WHERE id = :id AND status = \'menunggu\''
    );
    $update->execute([
        ':status' => $status,
        ':admin_id' => (int) $admin['id'],
        ':reason' => $status === 'ditolak' ? $reason : null,
        ':id' => $id,
    ]);
    if ($update->rowCount() !== 1) {
        $pdo->rollBack();
        json_response(409, ['success' => false, 'message' => 'Laporan sudah berubah. Muat ulang daftar.']);
    }
    $pdo->commit();
    json_response(200, ['success' => true, 'report' => ['id' => $id, 'status' => $status]]);
} catch (Throwable $error) {
    if (isset($pdo) && $pdo instanceof PDO && $pdo->inTransaction()) $pdo->rollBack();
    json_response(500, ['success' => false, 'message' => 'Status laporan gagal diperbarui.']);
}
