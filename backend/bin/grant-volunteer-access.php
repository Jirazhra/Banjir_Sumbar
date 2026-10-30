<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
$options = getopt('', ['admin-id:', 'granted-by-admin-id:']);
$adminId = filter_var($options['admin-id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
$grantorId = filter_var($options['granted-by-admin-id'] ?? null, FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]);
if (!is_int($adminId) || !is_int($grantorId)) {
    fwrite(STDERR, "Pemakaian: php backend/bin/grant-volunteer-access.php --admin-id=<ID> --granted-by-admin-id=<ID-admin-pemberi>\n");
    exit(2);
}
try {
    $pdo = database_connection();
    $active = $pdo->prepare('SELECT id, display_name FROM admins WHERE id=:id AND is_active=1');
    $active->execute([':id' => $adminId]);
    $target = $active->fetch();
    if (!is_array($target)) throw new RuntimeException('Target admin tidak ditemukan atau tidak aktif.');
    $active->execute([':id' => $grantorId]);
    if ($active->fetch() === false) throw new RuntimeException('Admin pemberi kewenangan tidak ditemukan atau tidak aktif.');
    $insert = $pdo->prepare('INSERT IGNORE INTO admin_permissions (admin_id,permission_key,granted_by_admin_id,granted_at) VALUES (:admin,:permission,:grantor,UTC_TIMESTAMP())');
    $insert->execute([':admin' => $adminId, ':permission' => 'volunteer.manage', ':grantor' => $grantorId]);
    fwrite(STDOUT, $insert->rowCount() === 1
        ? 'Kewenangan Volunteer diberikan kepada admin ID ' . $adminId . ' (' . (string) $target['display_name'] . ").\n"
        : 'Admin ID ' . $adminId . " sudah memiliki kewenangan Volunteer; tidak ada perubahan.\n");
} catch (Throwable $error) {
    error_log('[admin.grant_volunteer_access] ' . $error->getMessage());
    fwrite(STDERR, "Kewenangan Volunteer tidak diberikan. Periksa ID admin dan skema permission.\n");
    exit(1);
}
