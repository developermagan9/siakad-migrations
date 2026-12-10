-- Sesi login, refresh token (rotasi), dan token reset kata sandi.
--
-- Satu login = satu baris user_session (satu perangkat/browser). Setiap refresh memutar token:
-- baris refresh_token lama diberi rotated_at + replaced_by, lalu token baru dibuat untuk sesi yang
-- sama. Token yang sudah diputar lalu dipakai lagi (di luar masa toleransi) dianggap dicuri dan
-- seluruh sesinya dicabut. Yang disimpan hanya hash SHA-256 dari token, tidak pernah token asli.

CREATE TABLE user_session (
  id             BINARY(16)   NOT NULL,
  user_id        BINARY(16)   NOT NULL,
  ip_address     VARCHAR(45)  NULL,
  user_agent     VARCHAR(255) NULL,
  created_at     DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  last_seen_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  expires_at     DATETIME(6)  NOT NULL,
  revoked_at     DATETIME(6)  NULL,
  revoke_reason  VARCHAR(30)  NULL,
  PRIMARY KEY (id),
  KEY idx_user_session_user (user_id, revoked_at, expires_at),
  CONSTRAINT fk_user_session_user FOREIGN KEY (user_id) REFERENCES app_user (id),
  CONSTRAINT ck_user_session_revoke_reason CHECK (
    revoke_reason IS NULL OR revoke_reason IN (
      'LOGOUT', 'USER_REVOKED', 'ADMIN_REVOKED', 'PASSWORD_CHANGED', 'PASSWORD_RESET',
      'USER_DISABLED', 'REUSE_DETECTED'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE refresh_token (
  id           BINARY(16)   NOT NULL,
  session_id   BINARY(16)   NOT NULL,
  token_hash   CHAR(64)     NOT NULL,
  expires_at   DATETIME(6)  NOT NULL,
  rotated_at   DATETIME(6)  NULL,
  replaced_by  BINARY(16)   NULL,
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_refresh_token_hash (token_hash),
  KEY idx_refresh_token_session (session_id),
  CONSTRAINT fk_refresh_token_session FOREIGN KEY (session_id) REFERENCES user_session (id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE password_reset_token (
  id            BINARY(16)   NOT NULL,
  user_id       BINARY(16)   NOT NULL,
  token_hash    CHAR(64)     NOT NULL,
  expires_at    DATETIME(6)  NOT NULL,
  used_at       DATETIME(6)  NULL,
  requested_ip  VARCHAR(45)  NULL,
  created_at    DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (id),
  UNIQUE KEY uk_password_reset_token_hash (token_hash),
  KEY idx_password_reset_token_user (user_id, created_at),
  CONSTRAINT fk_password_reset_token_user FOREIGN KEY (user_id) REFERENCES app_user (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
