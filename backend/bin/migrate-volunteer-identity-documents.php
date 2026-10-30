<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
try {
    $pdo = database_connection();
    $tableCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name=:name');
    foreach (['admins', 'volunteer_registrations'] as $table) {
        $tableCheck->execute([':name' => $table]);
        if ((int) $tableCheck->fetchColumn() !== 1) {
            throw new RuntimeException('Required table is missing: ' . $table);
        }
    }

    $columns = [
        'place_of_birth' => 'MEDIUMTEXT NULL',
        'date_of_birth' => 'MEDIUMTEXT NULL',
        'social_media' => 'MEDIUMTEXT NULL',
    ];
    $columnCheck = $pdo->prepare('SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name=:table AND column_name=:column');
    foreach ($columns as $name => $definition) {
        $columnCheck->execute([':table' => 'volunteer_registrations', ':column' => $name]);
        if ((int) $columnCheck->fetchColumn() === 0) {
            $pdo->exec('ALTER TABLE volunteer_registrations ADD COLUMN ' . $name . ' ' . $definition);
        }
    }

    foreach (['admin_permissions', 'volunteer_registration_documents'] as $table) {
        $tableCheck->execute([':name' => $table]);
        if ((int) $tableCheck->fetchColumn() === 0) {
            // The migration file is static and contains only CREATE TABLE statements here.
            $migration = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/016_volunteer_identity_documents.sql');
            if (!is_string($migration)) throw new RuntimeException('Migration unavailable.');
            $statements = preg_split('/;\s*(?:\r?\n|$)/', $migration, -1, PREG_SPLIT_NO_EMPTY) ?: [];
            foreach ($statements as $statement) {
                $statement = trim(preg_replace('/^ALTER TABLE volunteer_registrations ADD COLUMN (place_of_birth|date_of_birth|social_media) [^;]+;?$/mi', '', $statement) ?? $statement);
                if ($statement !== '' && preg_match('/^CREATE TABLE IF NOT EXISTS (admin_permissions|volunteer_registration_documents)\s*\(/i', $statement, $matches) === 1 && $matches[1] === $table) {
                    $pdo->exec($statement);
                }
            }
            $tableCheck->execute([':name' => $table]);
            if ((int) $tableCheck->fetchColumn() !== 1) throw new RuntimeException('Migration did not create table: ' . $table);
        }
    }
    fwrite(STDOUT, "Skema identitas dan dokumen Volunteer tersedia; tidak ada data pendaftaran lama yang dihapus atau diubah.\n");
} catch (Throwable $error) {
    error_log('[volunteer.identity_documents_migration] ' . $error->getMessage());
    fwrite(STDERR, "Migrasi identitas/dokumen Volunteer gagal. Periksa konfigurasi database.\n");
    exit(1);
}
