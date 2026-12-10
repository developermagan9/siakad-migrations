# siakad-migrations — panduan pengembangan

Migrasi skema database SIAKAD (MySQL 8.4) beserta runner Go (`go:embed`). Repo ini dipisah dari
backend supaya perubahan skema dirilis terkontrol, dan aplikasi tidak pernah menjalankan DDL.

```
db/migration/         skrip migrasi SQL (V1__..., V2__..., dst.)
cmd/migrator/         entrypoint CLI Go (migrate | validate | info)
internal/migrator/    parser SQL (termasuk DELIMITER //), validasi versi & checksum
dev/                  HANYA LOKAL: setup database, akun, dan Super Admin awal
```

## Perintah runner

```bash
go build -o bin/siakad-migrations ./cmd/migrator

./bin/siakad-migrations migrate    # terapkan migrasi yang belum dijalankan
./bin/siakad-migrations validate   # pastikan skema sama dengan skrip (deteksi drift)
./bin/siakad-migrations info       # versi skema & daftar migrasi
```

Kode keluar: `0` sukses, `1` gagal, `2` salah pemakaian.

## Konfigurasi (environment)

| Variabel | Default | Keterangan |
|---|---|---|
| `DB_URL` | `jdbc:mysql://localhost:3316/siakad` | Juga mendukung `DB_HOST`, `DB_PORT`, `DB_NAME` atau `MIGRATOR_DSN` |
| `MIGRATOR_DB_USER` / `MIGRATOR_DB_PASSWORD` | `siakad_migrator` / `migrator_dev` | akun DDL; bukan akun aplikasi |

## Lokal

Infrastruktur MySQL datang dari `siakad-backend/docker/compose.yaml`. Setelah itu:

```bash
./dev/local-setup.sh
```

Script ini membuat database `siakad` (dan `siakad_test` untuk tes integrasi backend) beserta
akunnya, menjalankan migrasi, lalu membuat akun Super Admin pertama lewat
`siakad-backend/cmd/admin` (default lokal: `superadmin` / `Siakad2026`, wajib diganti saat login
pertama; ubah lewat `SUPERADMIN_USERNAME`, `SUPERADMIN_PASSWORD`, dst.). Aman dijalankan ulang.

Database tes: `DB_NAME=siakad_test ./bin/siakad-migrations migrate`.

## Isi skema saat ini

| Versi | Isi |
|---|---|
| V1 | `app_user` (termasuk penguncian & wajib ganti kata sandi), `role`, `permission`, `role_permission`, `user_role` |
| V2 | `user_session`, `refresh_token` (rotasi), `password_reset_token` |
| V3 | `audit_log` (append-only lewat trigger) |
| V4 | Izin bawaan (`user:read`, `user:write`, `role:read`, `role:write`) dan peran `SUPER_ADMIN` |
| V5 | Kolom `permission.self_service` (izin swalayan `*_own`, lihat di bawah) |
| V6 | `faculty`, `study_program` (jenjang D3/D4/S1/S2/S3/PROFESI) |
| V7 | `lecturer` (akun login opsional), `student` (akun login wajib, `nim` unik, dosen wali → `lecturer`) |
| V8 | Izin `faculty:*`, `lecturer:*`, `student:*`, `student:read_own`; peran bawaan `MAHASISWA` |

Akun pengguna **tidak** dibuat di migrasi; kredensial tidak boleh ada di repo.

## Aturan menulis migrasi

- Migrasi yang sudah dijalankan di server mana pun **tidak pernah diubah**. Selalu tambah versi
  baru (dicek otomatis oleh `TestScriptsAreNamedAndVersionedSequentially`: nama dan nomor versi berurutan).
- DDL MySQL tidak transaksional: satu migrasi untuk satu perubahan kecil, dan idempoten bila bisa.
- Pakai pola expand → migrate → contract. Skema harus kompatibel dengan versi aplikasi sekarang
  dan sebelumnya.
- PK `BINARY(16)` (UUID v7), waktu `DATETIME(6)` UTC (bukan `TIMESTAMP`), `utf8mb4_0900_ai_ci`,
  `VARCHAR` + `CHECK` (bukan `ENUM`).
- Trigger/prosedur memakai blok `DELIMITER` (contoh: `V3__audit_log.sql`).

## Menambah izin untuk modul baru

Kode izin harus sama dengan konstanta di `siakad-backend/pkg/permission`. Tambahkan lewat migrasi
baru (jangan ubah migrasi lama; contoh lengkap: `V8__seed_academic_permissions.sql`):

```sql
INSERT INTO permission (code, module, description, self_service, sort_order) VALUES
  ('krs:read',     'KRS', 'Lihat KRS semua mahasiswa', 0, 200),
  ('krs:read_own', 'KRS', 'Lihat KRS diri sendiri (swalayan)', 1, 210);

-- Agar daftar izin Super Admin di UI lengkap (secara efektif Super Admin sudah memiliki semua izin).
INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code FROM role r JOIN permission p ON p.code IN ('krs:read', 'krs:read_own')
 WHERE r.code = 'SUPER_ADMIN';

-- Izin swalayan untuk mahasiswa: INSERT IGNORE agar penyesuaian Super Admin lewat UI tidak ditimpa.
INSERT IGNORE INTO role_permission (role_id, permission_code)
SELECT id, 'krs:read_own' FROM role WHERE code = 'MAHASISWA';
```

**Izin swalayan** (`self_service = 1`, akhiran `_own`) hanya membuka data milik pemegangnya sendiri,
jadi admin boleh memberikannya walau tidak memilikinya (dikecualikan dari aturan anti-eskalasi di
backend). Izin yang membuka data orang lain **tidak boleh** ditandai swalayan.

Peran bawaan (`is_builtin = 1`): kodenya tetap dan tidak dapat dihapus. `SUPER_ADMIN` terkunci
penuh; `MAHASISWA` boleh diubah nama/deskripsi/izinnya oleh Super Admin lewat UI.

## Deploy ke VPS (CI/CD)

Push ke `main` → GitHub Actions: test → build image → kirim ke VPS → `deploy.sh migrate <sha>`
(runner dijalankan di jaringan Docker `siakad-net` dengan akun `siakad_migrator`). Merge repo ini
**sebelum** perubahan backend yang membutuhkan skema baru. Detail server: bagian "Deploy ke VPS" di
DEVELOPMENT.md siakad-backend.

## Artefak & Pengujian

- Image Docker (`Dockerfile`): dijalankan sebagai job deploy sebelum rilis backend.
- `go test -v ./...` memvalidasi penamaan, urutan versi, serta parsing SQL `DELIMITER //`.
