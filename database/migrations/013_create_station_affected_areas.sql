CREATE TABLE station_affected_areas (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    station_id VARCHAR(64) NOT NULL,
    area_name VARCHAR(180) NOT NULL,
    condition_description TEXT NOT NULL,
    source_name VARCHAR(180) NOT NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_station_affected_areas_station_updated (station_id, updated_at, id),
    CONSTRAINT fk_station_affected_areas_station FOREIGN KEY (station_id)
        REFERENCES monitoring_stations (id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
