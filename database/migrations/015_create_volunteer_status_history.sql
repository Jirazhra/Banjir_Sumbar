CREATE TABLE IF NOT EXISTS volunteer_registration_status_history (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    registration_id VARCHAR(64) NOT NULL,
    previous_status ENUM('received','reviewing','accepted','rejected') NOT NULL,
    new_status ENUM('received','reviewing','accepted','rejected') NOT NULL,
    admin_id BIGINT UNSIGNED NOT NULL,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reason VARCHAR(1000) NULL,
    PRIMARY KEY (id),
    KEY idx_volunteer_status_history_registration (registration_id, id),
    CONSTRAINT fk_volunteer_status_history_registration FOREIGN KEY (registration_id) REFERENCES volunteer_registrations(id) ON DELETE RESTRICT,
    CONSTRAINT fk_volunteer_status_history_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
