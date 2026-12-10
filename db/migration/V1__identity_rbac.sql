-- Pengguna dan RBAC (lihat dokumen 07): pengguna punya banyak peran, peran = kumpulan izin.
-- Izin didefinisikan di kode backend dan didaftarkan lewat migrasi (lihat V4).

CREATE TABLE app_user (
  id                    BINARY(16)   NOT NULL,
  username              VARCHAR(100) NOT NULL,
  email                 VARCHAR(254) NULL,
  full_name             VARCHAR(150) NOT NULL,
  password_hash         VARCHAR(255) NOT NULL,
  status                VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
  must_change_password  TINYINT(1)   NOT NULL DEFAULT 0,
  password_changed_at   DATETIME(6)  NULL,
  failed_login_count    INT          NOT NULL DEFAULT 0,
  locked_until          DATETIME(6)  NULL,
  last_login_at         DATETIME(6)  NULL,
  created_at            DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by            BINARY(16)   NULL,
  updated_at            DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by            BINARY(16)   NULL,
  version               BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_app_user_username (username),
  UNIQUE KEY uk_app_user_email (email),
  KEY idx_app_user_status (status),
  CONSTRAINT ck_app_user_status CHECK (status IN ('ACTIVE', 'DISABLED')),
  CONSTRAINT ck_app_user_failed_login_count CHECK (failed_login_count >= 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE role (
  id           BINARY(16)   NOT NULL,
  code         VARCHAR(50)  NOT NULL,
  name         VARCHAR(100) NOT NULL,
  description  VARCHAR(255) NULL,
  is_builtin   TINYINT(1)   NOT NULL DEFAULT 0,
  created_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by   BINARY(16)   NULL,
  updated_at   DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by   BINARY(16)   NULL,
  version      BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_role_code (code),
  CONSTRAINT ck_role_code CHECK (REGEXP_LIKE(code, '^[A-Z][A-Z0-9_]{1,49}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE permission (
  code         VARCHAR(100) NOT NULL,
  module       VARCHAR(50)  NOT NULL,
  description  VARCHAR(255) NOT NULL,
  sort_order   INT          NOT NULL DEFAULT 0,
  PRIMARY KEY (code),
  CONSTRAINT ck_permission_code CHECK (REGEXP_LIKE(code, '^[a-z][a-z_]*:[a-z][a-z_]*$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE role_permission (
  role_id          BINARY(16)   NOT NULL,
  permission_code  VARCHAR(100) NOT NULL,
  PRIMARY KEY (role_id, permission_code),
  KEY idx_role_permission_permission (permission_code),
  CONSTRAINT fk_role_permission_role FOREIGN KEY (role_id) REFERENCES role (id) ON DELETE CASCADE,
  CONSTRAINT fk_role_permission_permission FOREIGN KEY (permission_code) REFERENCES permission (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE user_role (
  user_id     BINARY(16)   NOT NULL,
  role_id     BINARY(16)   NOT NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16)   NULL,
  PRIMARY KEY (user_id, role_id),
  KEY idx_user_role_role (role_id),
  CONSTRAINT fk_user_role_user FOREIGN KEY (user_id) REFERENCES app_user (id),
  CONSTRAINT fk_user_role_role FOREIGN KEY (role_id) REFERENCES role (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
