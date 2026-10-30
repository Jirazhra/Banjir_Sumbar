<?php
declare(strict_types=1);

require __DIR__ . '/../_response.php';
require dirname(__DIR__, 2) . '/src/news_api.php';

if (($_SERVER['REQUEST_METHOD'] ?? '') === 'OPTIONS') { http_response_code(204); exit; }
if (($_SERVER['REQUEST_METHOD'] ?? '') !== 'GET') {
    header('Allow: GET, OPTIONS');
    json_response(405, ['success' => false, 'message' => 'Gunakan metode GET.']);
}
try {
    $page = filter_var($_GET['page'] ?? '1', FILTER_VALIDATE_INT, ['options' => ['min_range' => 1]]) ?: 1;
    $perPage = filter_var($_GET['per_page'] ?? '12', FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 50]]) ?: 12;
    $pdo = database_connection();
    $count = (int) $pdo->query("SELECT COUNT(*) FROM news_articles WHERE status = 'published'")->fetchColumn();
    $statement = $pdo->prepare("SELECT * FROM news_articles WHERE status = 'published' ORDER BY published_at DESC, id DESC LIMIT :limit OFFSET :offset");
    $statement->bindValue(':limit', $perPage + 1, PDO::PARAM_INT);
    $statement->bindValue(':offset', ($page - 1) * $perPage, PDO::PARAM_INT);
    $statement->execute();
    $rows = $statement->fetchAll();
    $hasMore = count($rows) > $perPage;
    if ($hasMore) array_pop($rows);
    json_response(200, ['success' => true, 'news' => array_map('news_payload', $rows), 'page' => $page, 'per_page' => $perPage, 'total' => $count, 'has_more' => $hasMore]);
} catch (Throwable $error) {
    news_log_failure('public.list', $error);
    json_response(500, ['success' => false, 'message' => 'Berita terkini sedang tidak tersedia.']);
}
