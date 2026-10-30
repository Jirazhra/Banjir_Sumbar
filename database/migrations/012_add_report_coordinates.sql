-- Coordinates are optional so existing reports remain valid without invented locations.
ALTER TABLE reports
    ADD COLUMN latitude DECIMAL(10, 7) NULL AFTER flood_depth_cm,
    ADD COLUMN longitude DECIMAL(10, 7) NULL AFTER latitude,
    ADD CONSTRAINT chk_reports_coordinate_pair
        CHECK ((latitude IS NULL AND longitude IS NULL) OR (latitude IS NOT NULL AND longitude IS NOT NULL)),
    ADD CONSTRAINT chk_reports_latitude_range
        CHECK (latitude IS NULL OR latitude BETWEEN -90 AND 90),
    ADD CONSTRAINT chk_reports_longitude_range
        CHECK (longitude IS NULL OR longitude BETWEEN -180 AND 180);
