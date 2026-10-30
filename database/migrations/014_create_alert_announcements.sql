CREATE TABLE alert_announcements (
    id VARCHAR(64) NOT NULL,
    title VARCHAR(180) NOT NULL,
    message TEXT NOT NULL,
    region_name VARCHAR(180) NULL,
    station_id VARCHAR(64) NULL,
    source_name VARCHAR(180) NOT NULL,
    status ENUM('draft', 'published') NOT NULL DEFAULT 'draft',
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    published_at DATETIME NULL,
    created_by_admin_id BIGINT UNSIGNED NOT NULL,
    updated_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_alert_announcements_public (status, is_active, published_at),
    KEY idx_alert_announcements_station (station_id),
    CONSTRAINT fk_alert_announcements_station FOREIGN KEY (station_id)
        REFERENCES monitoring_stations (id) ON DELETE RESTRICT,
    CONSTRAINT fk_alert_announcements_created_admin FOREIGN KEY (created_by_admin_id)
        REFERENCES admins (id) ON DELETE RESTRICT,
    CONSTRAINT fk_alert_announcements_updated_admin FOREIGN KEY (updated_by_admin_id)
        REFERENCES admins (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
