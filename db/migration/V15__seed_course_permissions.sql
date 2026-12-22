-- Izin modul Mata Kuliah (course:read, course:write).

INSERT INTO permission (code, module, description, self_service, sort_order) VALUES
  ('course:read',  'Mata Kuliah', 'Lihat daftar mata kuliah', 0, 160),
  ('course:write', 'Mata Kuliah', 'Tambah, ubah, dan hapus mata kuliah', 0, 170);

INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code
  FROM role r
  JOIN permission p ON p.code IN ('course:read', 'course:write')
 WHERE r.code = 'SUPER_ADMIN';
