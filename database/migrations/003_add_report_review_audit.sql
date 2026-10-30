ALTER TABLE reports
    ADD COLUMN processed_by_admin_id BIGINT UNSIGNED NULL AFTER status,
    ADD COLUMN processed_at DATETIME NULL AFTER processed_by_admin_id,
    ADD COLUMN rejection_reason VARCHAR(500) NULL AFTER processed_at,
    ADD KEY idx_reports_processed_by_admin (processed_by_admin_id),
    ADD CONSTRAINT fk_reports_processed_by_admin
        FOREIGN KEY (processed_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT;
