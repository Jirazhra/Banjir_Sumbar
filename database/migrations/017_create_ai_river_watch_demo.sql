-- Dedicated prototype table. Never merges into operational water_level_measurements.
CREATE TABLE IF NOT EXISTS ai_river_watch_demo_readings (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
  device_id VARCHAR(64) NOT NULL,
  height_cm DECIMAL(6,2) NOT NULL,
  diagnostic_score DECIMAL(8,2) NOT NULL,
  measured_at_utc DATETIME NOT NULL,
  received_at_utc DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  source_mode VARCHAR(32) NOT NULL DEFAULT 'camera_clear_v2',
  is_prototype TINYINT(1) NOT NULL DEFAULT 1,
  UNIQUE KEY uq_riverwatch_device_timestamp (device_id, measured_at_utc),
  KEY idx_riverwatch_latest (device_id, measured_at_utc, id),
  CONSTRAINT chk_riverwatch_height CHECK (height_cm BETWEEN 0 AND 18),
  CONSTRAINT chk_riverwatch_score CHECK (diagnostic_score >= 0),
  CONSTRAINT chk_riverwatch_prototype CHECK (is_prototype = 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
