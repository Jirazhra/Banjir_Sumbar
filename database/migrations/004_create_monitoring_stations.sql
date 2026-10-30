CREATE TABLE monitoring_stations (
    id VARCHAR(64) NOT NULL,
    name VARCHAR(160) NOT NULL,
    area VARCHAR(160) NOT NULL,
    street_name VARCHAR(200) NULL,
    station_type ENUM('awlr', 'arr', 'awlr_arr', 'cctv') NOT NULL,
    latitude DECIMAL(10,7) NOT NULL,
    longitude DECIMAL(10,7) NOT NULL,
    source_name VARCHAR(160) NULL,
    threshold_waspada_cm DECIMAL(10,2) NULL,
    threshold_siaga_cm DECIMAL(10,2) NULL,
    threshold_bahaya_cm DECIMAL(10,2) NULL,
    is_active TINYINT(1) NOT NULL DEFAULT 1,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_monitoring_stations_type_active (station_type, is_active),
    KEY idx_monitoring_stations_area (area),
    CONSTRAINT chk_monitoring_station_latitude CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_monitoring_station_longitude CHECK (longitude BETWEEN -180 AND 180),
    CONSTRAINT chk_monitoring_station_thresholds CHECK (
        (threshold_waspada_cm IS NULL AND threshold_siaga_cm IS NULL AND threshold_bahaya_cm IS NULL)
        OR (threshold_waspada_cm > 0 AND threshold_siaga_cm >= threshold_waspada_cm AND threshold_bahaya_cm >= threshold_siaga_cm)
    )
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE water_level_measurements (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    station_id VARCHAR(64) NOT NULL,
    level_cm DECIMAL(10,2) NOT NULL,
    measured_at DATETIME NOT NULL,
    recorded_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_water_level_station_time (station_id, measured_at),
    CONSTRAINT chk_water_level_nonnegative CHECK (level_cm >= 0),
    CONSTRAINT fk_water_level_station FOREIGN KEY (station_id) REFERENCES monitoring_stations(id) ON DELETE RESTRICT,
    CONSTRAINT fk_water_level_admin FOREIGN KEY (recorded_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE rainfall_measurements (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    station_id VARCHAR(64) NOT NULL,
    rainfall_mm DECIMAL(10,2) NOT NULL,
    measured_at DATETIME NOT NULL,
    recorded_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_rainfall_station_time (station_id, measured_at),
    CONSTRAINT chk_rainfall_nonnegative CHECK (rainfall_mm >= 0),
    CONSTRAINT fk_rainfall_station FOREIGN KEY (station_id) REFERENCES monitoring_stations(id) ON DELETE RESTRICT,
    CONSTRAINT fk_rainfall_admin FOREIGN KEY (recorded_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
