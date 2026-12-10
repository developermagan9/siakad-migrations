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
baru (jangan ubah V4):

```sql
INSERT INTO permission (code, module, description, sort_order) VALUES
  ('faculty:read',  'Fakultas', 'Lihat daftar dan detail fakultas', 100),
  ('faculty:write', 'Fakultas', 'Tambah dan ubah fakultas', 110);

-- Agar daftar izin Super Admin di UI lengkap (secara efektif Super Admin sudah memiliki semua izin).
INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code FROM role r JOIN permission p ON p.code IN ('faculty:read', 'faculty:write')
 WHERE r.code = 'SUPER_ADMIN';
```

## Artefak & Pengujian

- Image Docker (`Dockerfile`): dijalankan sebagai job deploy sebelum rilis backend.
- `go test -v ./...` memvalidasi penamaan, urutan versi, serta parsing SQL `DELIMITER //`.
