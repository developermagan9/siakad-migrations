-- Mata kuliah per program studi beserta prasyaratnya.

CREATE TABLE course (
  id                BINARY(16)   NOT NULL,
  study_program_id  BINARY(16)   NOT NULL,
  code              VARCHAR(20)  NOT NULL,
  name              VARCHAR(150) NOT NULL,
  credits           TINYINT      NOT NULL,
  semester          TINYINT      NOT NULL,
  type              VARCHAR(20)  NOT NULL,
  status            VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
  description       VARCHAR(1000) NULL,
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16)   NULL,
  updated_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by        BINARY(16)   NULL,
  version           BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_course_code (code),
  KEY idx_course_study_program (study_program_id, semester),
  CONSTRAINT fk_course_study_program FOREIGN KEY (study_program_id) REFERENCES study_program (id),
  CONSTRAINT ck_course_code CHECK (REGEXP_LIKE(code, '^[A-Z0-9][A-Z0-9_-]{0,19}$', 'c')),
  CONSTRAINT ck_course_credits CHECK (credits BETWEEN 1 AND 24),
  CONSTRAINT ck_course_semester CHECK (semester BETWEEN 1 AND 14),
  CONSTRAINT ck_course_type CHECK (type IN ('WAJIB', 'PILIHAN')),
  CONSTRAINT ck_course_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE course_prerequisite (
  course_id        BINARY(16)  NOT NULL,
  prerequisite_id  BINARY(16)  NOT NULL,
  created_at       DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (course_id, prerequisite_id),
  KEY idx_course_prerequisite_prerequisite (prerequisite_id),
  CONSTRAINT fk_course_prerequisite_course FOREIGN KEY (course_id) REFERENCES course (id) ON DELETE CASCADE,
  CONSTRAINT fk_course_prerequisite_prerequisite FOREIGN KEY (prerequisite_id) REFERENCES course (id),
  CONSTRAINT ck_course_prerequisite_self CHECK (course_id <> prerequisite_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
