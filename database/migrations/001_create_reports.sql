-- Report timestamps are stored as UTC in DATETIME columns.
-- Set the session timezone so CURRENT_TIMESTAMP defaults are generated in UTC.
SET time_zone = '+00:00';

CREATE TABLE reports (
    id VARCHAR(64) NOT NULL,
    location VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    occurred_at DATETIME NOT NULL COMMENT 'UTC; convert to Asia/Jakarta (WIB) when displaying',
    flood_depth_cm DECIMAL(20, 6) NULL,
    photo_path VARCHAR(1024) NOT NULL,
    photo_mime_type VARCHAR(127) NOT NULL,
    photo_size_bytes INT UNSIGNED NOT NULL,
    status ENUM('menunggu', 'terverifikasi', 'ditolak') NOT NULL DEFAULT 'menunggu',
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT 'UTC; corresponds to report creation/reportedAt',
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT 'UTC',
    PRIMARY KEY (id),
    KEY idx_reports_status_created_at (status, created_at),
    KEY idx_reports_occurred_at (occurred_at),
    CONSTRAINT chk_reports_flood_depth_positive
        CHECK (flood_depth_cm IS NULL OR flood_depth_cm > 0),
    CONSTRAINT chk_reports_photo_size
        CHECK (photo_size_bytes > 0 AND photo_size_bytes <= 10485760)
) ENGINE=InnoDB
  DEFAULT CHARACTER SET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;
