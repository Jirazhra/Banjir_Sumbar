<?php
declare(strict_types=1);
require dirname(__DIR__) . '/src/database.php';
try {
    $pdo = database_connection();
    $table = $pdo->query("SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='news_articles'")->fetchColumn();
    if ((int)$table !== 1) throw new RuntimeException('news_articles table missing');
    $columns = $pdo->query("SELECT column_name FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='news_articles'")->fetchAll(PDO::FETCH_COLUMN);
    if (in_array('uploaded_image_path', $columns, true)) { fwrite(STDOUT, "News image migration already applied; data preserved.\n"); exit(0); }
    $sql = file_get_contents(dirname(__DIR__, 2) . '/database/migrations/007_news_image_uploads.sql');
    if (!is_string($sql)) throw new RuntimeException('Migration unavailable');
    $pdo->exec($sql);
    fwrite(STDOUT, "News image upload migration applied; existing URLs preserved.\n");
} catch (Throwable $error) { error_log('[news.image_migration] ' . $error->getMessage()); fwrite(STDERR, "News image migration failed.\n"); exit(1); }
