USE peduliwarga;

CREATE TABLE users (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(120) NOT NULL,
  email VARCHAR(190) NOT NULL,
  phone VARCHAR(30) NULL,
  password_hash VARCHAR(255) NOT NULL,
  role ENUM('Warga', 'Admin') NOT NULL DEFAULT 'Warga',
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
    ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),
  KEY idx_users_role_active (role, is_active)
) ENGINE=InnoDB;

CREATE TABLE api_tokens (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id BIGINT UNSIGNED NOT NULL,
  token_hash CHAR(64) NOT NULL,
  expires_at DATETIME NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_api_tokens_hash (token_hash),
  KEY idx_api_tokens_user_expiry (user_id, expires_at),
  CONSTRAINT fk_tokens_user
    FOREIGN KEY (user_id) REFERENCES users (id)
    ON DELETE CASCADE
) ENGINE=InnoDB;

ALTER TABLE complaints
  ADD COLUMN reporter_id BIGINT UNSIGNED NULL AFTER id,
  ADD COLUMN photo_path VARCHAR(100) NULL AFTER response,
  ADD KEY idx_complaints_reporter_created (reporter_id, created_at),
  ADD CONSTRAINT fk_complaints_reporter
    FOREIGN KEY (reporter_id) REFERENCES users (id)
    ON DELETE SET NULL;

ALTER TABLE complaint_status_history
  ADD COLUMN changed_by BIGINT UNSIGNED NULL AFTER complaint_id,
  ADD CONSTRAINT fk_history_user
    FOREIGN KEY (changed_by) REFERENCES users (id)
    ON DELETE SET NULL;
