ALTER TABLE volunteer_registrations ADD COLUMN place_of_birth MEDIUMTEXT NULL;
ALTER TABLE volunteer_registrations ADD COLUMN date_of_birth MEDIUMTEXT NULL;
ALTER TABLE volunteer_registrations ADD COLUMN social_media MEDIUMTEXT NULL;

CREATE TABLE IF NOT EXISTS admin_permissions (
    admin_id BIGINT UNSIGNED NOT NULL,
    permission_key VARCHAR(64) NOT NULL,
    granted_by_admin_id BIGINT UNSIGNED NOT NULL,
    granted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (admin_id, permission_key),
    KEY idx_admin_permissions_granted_by (granted_by_admin_id),
    CONSTRAINT fk_admin_permissions_admin FOREIGN KEY (admin_id) REFERENCES admins(id) ON DELETE RESTRICT,
    CONSTRAINT fk_admin_permissions_grantor FOREIGN KEY (granted_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS volunteer_registration_documents (
    id VARCHAR(64) NOT NULL,
    registration_id VARCHAR(64) NOT NULL,
    document_type ENUM('ktp','student_card','guardian_permission','health_certificate') NOT NULL,
    encrypted_file_name VARCHAR(64) NOT NULL,
    mime_type ENUM('application/pdf','image/jpeg','image/png') NOT NULL,
    size_bytes INT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_volunteer_registration_document_type (registration_id, document_type),
    KEY idx_volunteer_registration_documents_registration (registration_id),
    CONSTRAINT fk_volunteer_documents_registration FOREIGN KEY (registration_id) REFERENCES volunteer_registrations(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
