-- Ruang kuliah (master data). Contoh tutorial "menambah fitur" — lihat DEVELOPMENT.md siakad-backend.
--
-- Pola tabel SIAKAD: PK UUID v7 BINARY(16), waktu DATETIME(6) UTC, kolom audit (created_*/updated_*),
-- version untuk optimistic locking, dan CHECK (bukan ENUM) agar nilai baru cukup lewat migrasi kecil.

CREATE TABLE room (
  id          BINARY(16)   NOT NULL,
  code        VARCHAR(20)  NOT NULL,
  name        VARCHAR(100) NOT NULL,
  building    VARCHAR(100) NOT NULL,
  floor       SMALLINT     NULL,
  capacity    SMALLINT     NOT NULL,
  type        VARCHAR(20)  NOT NULL,
  status      VARCHAR(20)  NOT NULL DEFAULT 'ACTIVE',
  notes       VARCHAR(500) NULL,
  created_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by  BINARY(16)   NULL,
  updated_at  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by  BINARY(16)   NULL,
  version     BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_room_code (code),
  KEY idx_room_building (building),
  CONSTRAINT ck_room_code CHECK (REGEXP_LIKE(code, '^[A-Z0-9][A-Z0-9_-]{0,19}$', 'c')),
  CONSTRAINT ck_room_floor CHECK (floor IS NULL OR floor BETWEEN -5 AND 100),
  CONSTRAINT ck_room_capacity CHECK (capacity BETWEEN 1 AND 1000),
  CONSTRAINT ck_room_type CHECK (type IN ('KELAS', 'LAB', 'AULA', 'SEMINAR')),
  CONSTRAINT ck_room_status CHECK (status IN ('ACTIVE', 'INACTIVE'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
