-- Dosen dan mahasiswa (dokumen 05, ERD: APP_USER ||--o| STUDENT/LECTURER).
--
-- Setiap mahasiswa punya tepat satu akun login (username = NIM); "data milik sendiri" berarti
-- student.user_id = pengguna yang sedang masuk. Dosen boleh belum punya akun.

CREATE TABLE lecturer (
  id                BINARY(16)   NOT NULL,
  user_id           BINARY(16)   NULL,
  nidn              VARCHAR(20)  NULL,
  full_name         VARCHAR(150) NOT NULL,
  email             VARCHAR(254) NULL,
  study_program_id  BINARY(16)   NULL,
  status            VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16)   NULL,
  updated_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by        BINARY(16)   NULL,
  version           BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_lecturer_user (user_id),
  UNIQUE KEY uk_lecturer_nidn (nidn),
  KEY idx_lecturer_study_program (study_program_id),
  CONSTRAINT fk_lecturer_user FOREIGN KEY (user_id) REFERENCES app_user (id),
  CONSTRAINT fk_lecturer_study_program FOREIGN KEY (study_program_id) REFERENCES study_program (id),
  CONSTRAINT ck_lecturer_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

CREATE TABLE student (
  id                BINARY(16)   NOT NULL,
  user_id           BINARY(16)   NOT NULL,
  nim               VARCHAR(20)  NOT NULL,
  full_name         VARCHAR(150) NOT NULL,
  study_program_id  BINARY(16)   NOT NULL,
  entry_year        SMALLINT     NOT NULL,
  status            VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
  gender            CHAR(1)      NULL,
  birth_place       VARCHAR(100) NULL,
  birth_date        DATE         NULL,
  phone             VARCHAR(30)  NULL,
  address           VARCHAR(500) NULL,
  advisor_id        BINARY(16)   NULL,
  created_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by        BINARY(16)   NULL,
  updated_at        DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by        BINARY(16)   NULL,
  version           BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_student_user (user_id),
  UNIQUE KEY uk_student_nim (nim),
  KEY idx_student_study_program (study_program_id, entry_year),
  KEY idx_student_advisor (advisor_id),
  CONSTRAINT fk_student_user FOREIGN KEY (user_id) REFERENCES app_user (id),
  CONSTRAINT fk_student_study_program FOREIGN KEY (study_program_id) REFERENCES study_program (id),
  CONSTRAINT fk_student_advisor FOREIGN KEY (advisor_id) REFERENCES lecturer (id),
  CONSTRAINT ck_student_status CHECK (status IN ('ACTIVE', 'LEAVE', 'GRADUATED', 'DROPPED_OUT', 'INACTIVE')),
  CONSTRAINT ck_student_gender CHECK (gender IS NULL OR gender IN ('L', 'P')),
  CONSTRAINT ck_student_entry_year CHECK (entry_year BETWEEN 1950 AND 2100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
