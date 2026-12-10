-- Izin modul Ruang Kuliah (langkah 2 tutorial). Kode izin harus sama dengan konstanta di
-- siakad-backend pkg/permission (permission.RoomRead / permission.RoomWrite).

INSERT INTO permission (code, module, description, self_service, sort_order) VALUES
  ('room:read',  'Ruang Kuliah', 'Lihat data ruang kuliah', 0, 120),
  ('room:write', 'Ruang Kuliah', 'Tambah, ubah, dan hapus ruang kuliah', 0, 130);

-- Agar daftar izin Super Admin di UI lengkap (secara efektif Super Admin sudah memiliki semua izin).
INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code
  FROM role r
  JOIN permission p ON p.code IN ('room:read', 'room:write')
 WHERE r.code = 'SUPER_ADMIN';
