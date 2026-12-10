# siakad-migrations

Migrasi skema MySQL 8.4 SIAKAD beserta runner Go (`migrate` | `validate` | `info`). Aplikasi tidak
pernah menjalankan DDL.

## Menjalankan lokal

```bash
./dev/local-setup.sh   # database, migrasi, akun superadmin / Siakad2026
```

## Perintah

```bash
go build -o bin/siakad-migrations ./cmd/migrator
./bin/siakad-migrations migrate    # atau: validate, info
go test ./...
```

Migrasi yang sudah dijalankan tidak pernah diubah; selalu tambah versi baru. Detail:
[DEVELOPMENT.md](DEVELOPMENT.md).
