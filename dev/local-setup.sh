#!/usr/bin/env bash
# Menyiapkan database lokal: database & akun -> migrasi -> akun Super Admin pertama.
# Prasyarat: infrastruktur lokal dari siakad-backend sudah jalan
#   (cd ../siakad-backend && docker compose -f docker/compose.yaml up -d mysql redis mailpit)
# Aman dijalankan berulang; hanya migrasi yang belum pernah dijalankan yang diterapkan, dan akun
# Super Admin hanya dibuat bila belum ada.
#
# HANYA LOKAL. Kredensial Super Admin default di bawah hanya untuk pengembangan; saat login pertama
# kata sandi wajib diganti.
set -euo pipefail
cd "$(dirname "$0")/.."

MYSQL_CONTAINER="${MYSQL_CONTAINER:-siakad-mysql}"
MYSQL_ROOT_PASSWORD="${MYSQL_ROOT_PASSWORD:-root_dev}"
SUPERADMIN_USERNAME="${SUPERADMIN_USERNAME:-superadmin}"
SUPERADMIN_FULL_NAME="${SUPERADMIN_FULL_NAME:-Super Admin}"
SUPERADMIN_EMAIL="${SUPERADMIN_EMAIL:-superadmin@siakad.local}"
SUPERADMIN_PASSWORD="${SUPERADMIN_PASSWORD:-Siakad2026}"

echo "==> Menunggu MySQL ($MYSQL_CONTAINER) siap"
until docker exec -e MYSQL_PWD="$MYSQL_ROOT_PASSWORD" "$MYSQL_CONTAINER" mysqladmin ping -h127.0.0.1 -uroot --silent >/dev/null 2>&1; do
  sleep 2
done

echo "==> Database & akun"
docker exec -i -e MYSQL_PWD="$MYSQL_ROOT_PASSWORD" "$MYSQL_CONTAINER" mysql -uroot < dev/setup-local-db.sql

echo "==> Dependensi runner"
pnpm install --frozen-lockfile --silent

echo "==> Migrasi"
node src/cli.ts migrate
node src/cli.ts info

SUPERADMIN_ARGS=(--username "$SUPERADMIN_USERNAME" --full-name "$SUPERADMIN_FULL_NAME" --email "$SUPERADMIN_EMAIL" --if-not-exists)
if [ -d ../siakad-backend-nest ]; then
  echo "==> Akun Super Admin ($SUPERADMIN_USERNAME)"
  (
    cd ../siakad-backend-nest
    pnpm install --frozen-lockfile --silent
    pnpm -s build
    SIAKAD_ADMIN_PASSWORD="$SUPERADMIN_PASSWORD" node dist/admin.js create-superadmin "${SUPERADMIN_ARGS[@]}"
  )
elif [ -d ../siakad-backend ]; then
  echo "==> Akun Super Admin ($SUPERADMIN_USERNAME)"
  (
    cd ../siakad-backend
    SIAKAD_ADMIN_PASSWORD="$SUPERADMIN_PASSWORD" SIAKAD_PROFILE=local go run ./cmd/admin create-superadmin "${SUPERADMIN_ARGS[@]}"
  )
fi

echo "==> Selesai"
