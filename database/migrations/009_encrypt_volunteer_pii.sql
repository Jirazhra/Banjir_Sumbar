ALTER TABLE volunteer_registrations
    MODIFY full_name MEDIUMTEXT NOT NULL,
    MODIFY whatsapp MEDIUMTEXT NOT NULL,
    MODIFY whatsapp_normalized CHAR(64) NOT NULL,
    MODIFY email MEDIUMTEXT NOT NULL,
    MODIFY email_normalized CHAR(64) NOT NULL,
    MODIFY domicile MEDIUMTEXT NOT NULL,
    MODIFY skills MEDIUMTEXT NULL,
    MODIFY motivation MEDIUMTEXT NOT NULL;
