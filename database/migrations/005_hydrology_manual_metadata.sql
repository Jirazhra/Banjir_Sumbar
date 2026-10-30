ALTER TABLE monitoring_stations
    ADD COLUMN water_level_reference VARCHAR(255) NULL AFTER source_name,
    ADD COLUMN water_level_reference_source VARCHAR(255) NULL AFTER water_level_reference,
    ADD COLUMN water_level_reference_verified_at DATETIME NULL AFTER water_level_reference_source,
    ADD COLUMN threshold_source_name VARCHAR(255) NULL AFTER threshold_bahaya_cm,
    ADD COLUMN measurement_stale_after_minutes INT UNSIGNED NULL AFTER threshold_source_name;

ALTER TABLE water_level_measurements
    ADD COLUMN source_name VARCHAR(255) NULL AFTER measured_at,
    ADD COLUMN is_training TINYINT(1) NULL DEFAULT NULL AFTER source_name,
    ADD COLUMN record_status ENUM('active', 'superseded', 'void') NOT NULL DEFAULT 'active' AFTER is_training,
    ADD COLUMN supersedes_id BIGINT UNSIGNED NULL AFTER record_status,
    ADD COLUMN superseded_by_id BIGINT UNSIGNED NULL AFTER supersedes_id,
    ADD COLUMN correction_reason VARCHAR(500) NULL AFTER superseded_by_id,
    ADD KEY idx_water_level_dedupe (station_id, measured_at, record_status),
    ADD CONSTRAINT fk_water_level_supersedes FOREIGN KEY (supersedes_id) REFERENCES water_level_measurements(id) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_water_level_superseded_by FOREIGN KEY (superseded_by_id) REFERENCES water_level_measurements(id) ON DELETE RESTRICT;

ALTER TABLE rainfall_measurements
    ADD COLUMN period_start DATETIME NULL AFTER rainfall_mm,
    ADD COLUMN period_end DATETIME NULL AFTER period_start,
    ADD COLUMN source_name VARCHAR(255) NULL AFTER measured_at,
    ADD COLUMN is_training TINYINT(1) NULL DEFAULT NULL AFTER source_name,
    ADD COLUMN record_status ENUM('active', 'superseded', 'void') NOT NULL DEFAULT 'active' AFTER is_training,
    ADD COLUMN supersedes_id BIGINT UNSIGNED NULL AFTER record_status,
    ADD COLUMN superseded_by_id BIGINT UNSIGNED NULL AFTER supersedes_id,
    ADD COLUMN correction_reason VARCHAR(500) NULL AFTER superseded_by_id,
    ADD KEY idx_rainfall_dedupe (station_id, period_start, period_end, record_status),
    ADD CONSTRAINT chk_rain_period_order CHECK (period_start IS NULL OR period_end IS NULL OR period_end > period_start),
    ADD CONSTRAINT fk_rainfall_supersedes FOREIGN KEY (supersedes_id) REFERENCES rainfall_measurements(id) ON DELETE RESTRICT,
    ADD CONSTRAINT fk_rainfall_superseded_by FOREIGN KEY (superseded_by_id) REFERENCES rainfall_measurements(id) ON DELETE RESTRICT;

