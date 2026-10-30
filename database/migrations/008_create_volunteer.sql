CREATE TABLE volunteer_programs (
    id VARCHAR(64) NOT NULL,
    title VARCHAR(180) NOT NULL,
    description TEXT NOT NULL,
    location VARCHAR(240) NOT NULL,
    schedule VARCHAR(240) NOT NULL,
    organizer VARCHAR(180) NULL,
    tasks TEXT NOT NULL,
    requirements TEXT NOT NULL,
    image_url VARCHAR(2048) NULL,
    uploaded_image_path VARCHAR(255) NULL,
    uploaded_image_mime_type VARCHAR(32) NULL,
    uploaded_image_size_bytes INT UNSIGNED NULL,
    status ENUM('draft','published') NOT NULL DEFAULT 'draft',
    registration_status ENUM('open','closed') NOT NULL DEFAULT 'closed',
    created_by_admin_id BIGINT UNSIGNED NOT NULL,
    updated_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_volunteer_programs_public (status, registration_status, updated_at),
    CONSTRAINT fk_volunteer_program_created_admin FOREIGN KEY (created_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT,
    CONSTRAINT fk_volunteer_program_updated_admin FOREIGN KEY (updated_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE volunteer_registrations (
    id VARCHAR(64) NOT NULL,
    program_id VARCHAR(64) NOT NULL,
    full_name VARCHAR(180) NOT NULL,
    whatsapp VARCHAR(32) NOT NULL,
    whatsapp_normalized VARCHAR(24) NOT NULL,
    email VARCHAR(254) NOT NULL,
    email_normalized VARCHAR(254) NOT NULL,
    domicile VARCHAR(240) NOT NULL,
    skills TEXT NULL,
    motivation TEXT NOT NULL,
    consent_at DATETIME NOT NULL,
    status ENUM('received','reviewing','accepted','rejected') NOT NULL DEFAULT 'received',
    submitted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    UNIQUE KEY uq_volunteer_registration_phone (program_id, whatsapp_normalized),
    UNIQUE KEY uq_volunteer_registration_email (program_id, email_normalized),
    KEY idx_volunteer_registrations_submitted (submitted_at),
    CONSTRAINT fk_volunteer_registration_program FOREIGN KEY (program_id) REFERENCES volunteer_programs(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE volunteer_submission_limits (
    ip_hash CHAR(64) NOT NULL,
    attempted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_volunteer_submission_limits_ip_time (ip_hash, attempted_at)
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
