CREATE TABLE donation_campaigns (
    id VARCHAR(64) NOT NULL,
    title VARCHAR(180) NOT NULL,
    description MEDIUMTEXT NOT NULL,
    location VARCHAR(240) NULL,
    organizer VARCHAR(180) NOT NULL,
    target_rupiah BIGINT UNSIGNED NULL,
    starts_at DATETIME NULL,
    ends_at DATETIME NULL,
    image_url VARCHAR(2048) NULL,
    uploaded_image_path VARCHAR(255) NULL,
    uploaded_image_mime_type VARCHAR(32) NULL,
    uploaded_image_size_bytes INT UNSIGNED NULL,
    status ENUM('draft','published','closed') NOT NULL DEFAULT 'draft',
    published_at DATETIME NULL,
    created_by_admin_id BIGINT UNSIGNED NOT NULL,
    updated_by_admin_id BIGINT UNSIGNED NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_donation_campaigns_public (status, starts_at, ends_at),
    KEY idx_donation_campaigns_updated (updated_at),
    CONSTRAINT fk_donation_campaign_created_admin FOREIGN KEY (created_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT,
    CONSTRAINT fk_donation_campaign_updated_admin FOREIGN KEY (updated_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_payment_config (
    id TINYINT UNSIGNED NOT NULL,
    bank_name VARCHAR(100) NOT NULL,
    account_name VARCHAR(180) NOT NULL,
    account_number VARCHAR(64) NOT NULL,
    instructions VARCHAR(500) NULL,
    updated_by_admin_id BIGINT UNSIGNED NOT NULL,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    CONSTRAINT fk_donation_payment_config_admin FOREIGN KEY (updated_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_confirmations (
    id VARCHAR(64) NOT NULL,
    campaign_id VARCHAR(64) NOT NULL,
    amount_rupiah BIGINT UNSIGNED NOT NULL,
    donor_name MEDIUMTEXT NULL,
    donor_contact MEDIUMTEXT NULL,
    is_anonymous TINYINT(1) NOT NULL DEFAULT 0,
    payment_method ENUM('bank_transfer') NOT NULL DEFAULT 'bank_transfer',
    proof_path VARCHAR(255) NOT NULL,
    proof_mime_type VARCHAR(32) NOT NULL,
    proof_size_bytes INT UNSIGNED NOT NULL,
    status ENUM('pending','verified','rejected') NOT NULL DEFAULT 'pending',
    submitted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_donation_confirmations_campaign_status (campaign_id,status),
    KEY idx_donation_confirmations_submitted (submitted_at),
    CONSTRAINT fk_donation_confirmation_campaign FOREIGN KEY (campaign_id) REFERENCES donation_campaigns(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_processing_history (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
    donation_id VARCHAR(64) NOT NULL,
    old_status ENUM('pending','verified','rejected') NOT NULL,
    new_status ENUM('verified','rejected') NOT NULL,
    reason VARCHAR(500) NULL,
    processed_by_admin_id BIGINT UNSIGNED NOT NULL,
    processed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (id),
    KEY idx_donation_processing_history_donation (donation_id,processed_at),
    CONSTRAINT fk_donation_history_donation FOREIGN KEY (donation_id) REFERENCES donation_confirmations(id) ON DELETE RESTRICT,
    CONSTRAINT fk_donation_history_admin FOREIGN KEY (processed_by_admin_id) REFERENCES admins(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE donation_submission_limits (
    ip_hash CHAR(64) NOT NULL,
    attempted_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    KEY idx_donation_submission_ip_time (ip_hash,attempted_at)
) ENGINE=InnoDB DEFAULT CHARACTER SET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
