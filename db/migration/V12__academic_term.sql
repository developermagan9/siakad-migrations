-- Periode akademik (tahun akademik + semester). Dipakai modul kelas & jadwal, KRS, dan nilai.
--
-- Tahun akademik disimpan sebagai tahun awalnya (2026 = "2026/2027"), jadi tidak perlu tabel
-- academic_year tersendiri. Kode periode mengikuti format PDDikti: <tahun><1|2|3>
-- (1 = ganjil, 2 = genap, 3 = pendek), dihitung database agar selalu konsisten.
--
-- Hanya SATU periode yang boleh aktif: active_flag bernilai 1 untuk periode aktif dan NULL untuk
-- yang lain, dan UNIQUE KEY mengizinkan banyak NULL. Aplikasi mengganti periode aktif dalam satu
-- transaksi (nonaktifkan yang lama, aktifkan yang baru).

CREATE TABLE academic_term (
  id              BINARY(16)   NOT NULL,
  start_year      SMALLINT     NOT NULL,
  semester        VARCHAR(10)  NOT NULL,
  code            CHAR(5)      GENERATED ALWAYS AS (
                    CONCAT(start_year, CASE semester WHEN 'GANJIL' THEN '1' WHEN 'GENAP' THEN '2' ELSE '3' END)
                  ) STORED,
  start_date      DATE         NOT NULL,
  end_date        DATE         NOT NULL,
  krs_start_date  DATE         NULL,
  krs_end_date    DATE         NULL,
  is_active       TINYINT(1)   NOT NULL DEFAULT 0,
  active_flag     TINYINT      GENERATED ALWAYS AS (IF(is_active = 1, 1, NULL)) STORED,
  created_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  created_by      BINARY(16)   NULL,
  updated_at      DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6) ON UPDATE CURRENT_TIMESTAMP(6),
  updated_by      BINARY(16)   NULL,
  version         BIGINT       NOT NULL DEFAULT 0,
  PRIMARY KEY (id),
  UNIQUE KEY uk_academic_term_period (start_year, semester),
  UNIQUE KEY uk_academic_term_code (code),
  UNIQUE KEY uk_academic_term_active (active_flag),
  CONSTRAINT ck_academic_term_year CHECK (start_year BETWEEN 2000 AND 2100),
  CONSTRAINT ck_academic_term_semester CHECK (semester IN ('GANJIL', 'GENAP', 'PENDEK')),
  CONSTRAINT ck_academic_term_dates CHECK (end_date > start_date),
  CONSTRAINT ck_academic_term_krs_pair CHECK ((krs_start_date IS NULL) = (krs_end_date IS NULL)),
  CONSTRAINT ck_academic_term_krs_dates CHECK (
    krs_start_date IS NULL OR (krs_start_date <= krs_end_date AND krs_end_date <= end_date))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
