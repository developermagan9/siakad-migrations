-- Izin modul Periode Akademik. Kode izin harus sama dengan konstanta di siakad-backend
-- pkg/permission (permission.AcademicTermRead / permission.AcademicTermWrite).
--
-- Periode yang sedang aktif (GET /academic-terms/active) dapat dibaca semua pengguna yang masuk
-- tanpa izin ini, karena dosen dan mahasiswa membutuhkannya untuk jadwal dan KRS.

INSERT INTO permission (code, module, description, self_service, sort_order) VALUES
  ('academic_term:read',  'Periode Akademik', 'Lihat daftar periode akademik', 0, 140),
  ('academic_term:write', 'Periode Akademik', 'Tambah, ubah, hapus, dan aktifkan periode akademik', 0, 150);

-- Agar daftar izin Super Admin di UI lengkap (secara efektif Super Admin sudah memiliki semua izin).
INSERT INTO role_permission (role_id, permission_code)
SELECT r.id, p.code
  FROM role r
  JOIN permission p ON p.code IN ('academic_term:read', 'academic_term:write')
 WHERE r.code = 'SUPER_ADMIN';
