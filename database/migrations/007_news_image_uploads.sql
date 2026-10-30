ALTER TABLE news_articles
    MODIFY image_url VARCHAR(2048) NULL,
    ADD COLUMN uploaded_image_path VARCHAR(255) NULL AFTER image_url,
    ADD COLUMN uploaded_image_mime_type VARCHAR(32) NULL AFTER uploaded_image_path,
    ADD COLUMN uploaded_image_size_bytes INT UNSIGNED NULL AFTER uploaded_image_mime_type;
