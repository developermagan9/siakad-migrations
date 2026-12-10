# siakad-migrations

Skema database **SIAKAD (Sistem Informasi Akademik) Universitas Sanata Dharma** (MySQL 8.4) dalam
bentuk migrasi SQL berversi, beserta runner Go untuk menerapkan dan memvalidasinya.

Project ini terdiri dari tiga repositori: **siakad-backend** (API), **siakad-frontend** (aplikasi
web), dan **siakad-migrations** (skema database).

## Isi skema

| Versi | Isi                                                                 |
| ----- | ------------------------------------------------------------------- |
| V1    | Pengguna, peran, izin                                               |
| V2    | Sesi login, refresh token, token reset kata sandi                   |
| V3    | Audit log (append-only)                                             |
| V4    | Izin bawaan dan peran Super Admin                                   |

## Prinsip

- Dipisah dari backend: aplikasi hanya punya hak DML, perubahan skema dirilis terkontrol lewat repo
  ini.
- Migrasi yang sudah dijalankan tidak pernah diubah; perubahan selalu berupa versi baru.
- Primary key UUID v7, waktu `DATETIME(6)` UTC, charset `utf8mb4`.

Panduan pengembangan: [DEVELOPMENT.md](DEVELOPMENT.md).
