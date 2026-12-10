-- Izin bawaan dan peran Super Admin.
--
-- Kode izin harus sama dengan konstanta di siakad-backend (pkg/permission). Izin baru untuk modul
-- baru ditambahkan lewat migrasi baru, bukan dengan mengubah file ini.
--
-- SUPER_ADMIN otomatis memiliki SEMUA izin (diperiksa di backend), termasuk izin yang ditambahkan
-- nanti; baris role_permission di bawah hanya agar daftar izinnya tampil lengkap di UI.
--
-- Akun Super Admin pertama TIDAK dibuat di sini (kredensial tidak boleh ada di migrasi).
-- Buat dengan: siakad-backend `go run ./cmd/admin create-superadmin` (lihat README backend).

INSERT INTO permission (code, module, description, sort_order) VALUES
  ('user:read',  'Pengguna', 'Lihat daftar dan detail pengguna', 10),
  ('user:write', 'Pengguna', 'Tambah dan ubah pengguna, atur peran, status, reset kata sandi, cabut sesi', 20),
  ('role:read',  'Peran',    'Lihat daftar peran dan izinnya', 30),
  ('role:write', 'Peran',    'Tambah, ubah, dan hapus peran beserta izinnya', 40);

INSERT INTO role (id, code, name, description, is_builtin) VALUES (
  UUID_TO_BIN('01938a70-0000-7000-8100-000000000001'),
  'SUPER_ADMIN',
  'Super Admin',
  'Akses penuh ke seluruh fitur. Peran bawaan, tidak dapat diubah atau dihapus.',
  1
);

INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code
  FROM role r
  CROSS JOIN permission p
 WHERE r.code = 'SUPER_ADMIN';
