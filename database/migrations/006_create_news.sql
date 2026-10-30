CREATE TABLE news_articles (
    id VARCHAR(64) NOT NULL,
    title VARCHAR(180) NOT NULL,
    summary VARCHAR(600) NOT NULL,
    image_url VARCHAR(2048) NOT NULL,
    source_name VARCHAR(120) NOT NULL,
    article_url VARCHAR(2048) NOT NULL,
    status ENUM('draft', 'published') NOT NULL DEFAULT 'draft',
    published_at DATETIME NULL,
    created_by_admin_id BIGINT UNSIGNED NOT NULL,
    updated_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_news_articles_status_published_at (status, published_at),
    KEY idx_news_articles_updated_at (updated_at),
    CONSTRAINT fk_news_articles_created_admin FOREIGN KEY (created_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT,
    CONSTRAINT fk_news_articles_updated_admin FOREIGN KEY (updated_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
