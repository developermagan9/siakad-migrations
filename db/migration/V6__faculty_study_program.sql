-- Fakultas dan program studi.

CREATE TABLE faculty (
  id          BINARY(16)   NOT NULL,
  code        VARCHAR(20)  NOT NULL,
  name        VARCHAR(150) NOT NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16)   NULL,
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16)   NULL,
  version     BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_faculty_code (code),
  CONSTRAINT ck_faculty_code CHECK (REGEXP_LIKE(code, '^[A-Z0-9][A-Z0-9_-]{0,19}$', 'c'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE study_program (
  id          BINARY(16)   NOT NULL,
  faculty_id  BINARY(16)   NOT NULL,
  code        VARCHAR(20)  NOT NULL,
  name        VARCHAR(150) NOT NULL,
  level       VARCHAR(10)  NOT NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16)   NULL,
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16)   NULL,
  version     BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_study_program_code (code),
  KEY idx_study_program_faculty (faculty_id),
  CONSTRAINT fk_study_program_faculty FOREIGN KEY (faculty_id) REFERENCES faculty (id),
  CONSTRAINT ck_study_program_code CHECK (REGEXP_LIKE(code, '^[A-Z0-9][A-Z0-9_-]{0,19}$', 'c')),
  CONSTRAINT ck_study_program_level CHECK (level IN ('D3', 'D4', 'S1', 'S2', 'S3', 'PROFESI'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
