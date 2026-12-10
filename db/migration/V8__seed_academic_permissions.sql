-- Izin data akademik dan peran bawaan MAHASISWA.
--
-- Kode izin harus sama dengan siakad-backend pkg/permission. MAHASISWA adalah peran bawaan: tidak
-- dapat dihapus, kodenya tetap, tetapi izinnya boleh disesuaikan Super Admin lewat UI. Migrasi
-- berikutnya hanya MENAMBAH izin ke peran ini (INSERT IGNORE), tidak menimpa penyesuaian.

INSERT INTO permission (code, module, description, self_service, sort_order) VALUES
  ('faculty:read',     'Fakultas & Prodi', 'Lihat fakultas dan program studi', 0, 50),
  ('faculty:write',    'Fakultas & Prodi', 'Tambah, ubah, dan hapus fakultas serta program studi', 0, 60),
  ('lecturer:read',    'Dosen',            'Lihat data dosen', 0, 70),
  ('lecturer:write',   'Dosen',            'Tambah dan ubah data dosen', 0, 80),
  ('student:read',     'Mahasiswa',        'Lihat data semua mahasiswa', 0, 90),
  ('student:write',    'Mahasiswa',        'Tambah dan ubah data mahasiswa, kirim aktivasi akun', 0, 100),
  ('student:read_own', 'Mahasiswa',        'Lihat biodata diri sendiri (swalayan)', 1, 110);

INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code
  FROM role r
  JOIN permission p ON p.code IN ('faculty:read', 'faculty:write', 'lecturer:read', 'lecturer:write',
                                  'student:read', 'student:write', 'student:read_own')
 WHERE r.code = 'SUPER_ADMIN';

INSERT INTO role (id, code, name, description, is_builtin) VALUES (
  UUID_TO_BIN('01938a70-0000-7000-8100-000000000002'),
  'MAHASISWA',
  'Mahasiswa',
  'Peran bawaan mahasiswa, diberikan otomatis saat data mahasiswa dibuat. Izinnya dapat disesuaikan Super Admin.',
  1
);

INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, 'student:read_own' FROM role r WHERE r.code = 'MAHASISWA';
