-- Izin swalayan: izin yang hanya membuka data milik pemegangnya sendiri (akhiran `_own`, mis.
-- `student:read_own`). Memberikannya tidak bisa menaikkan hak si pemberi, jadi backend
-- mengecualikannya dari aturan anti-eskalasi (aktor hanya boleh memberi izin yang ia miliki).

ALTER TABLE permission
  ADD COLUMN self_service TINYINT(1) NOT NULL DEFAULT 0 AFTER description;
