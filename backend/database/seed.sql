USE peduliwarga;

INSERT INTO complaints
  (reporter_name, title, category, location, description, status, response)
SELECT
  'Mutiara Wahyuni', 'Jalan berlubang', 'Infrastruktur', 'Jl. Melati',
  'Terdapat jalan berlubang yang membahayakan pengendara.',
  'Diproses', 'Petugas telah menjadwalkan perbaikan.'
WHERE NOT EXISTS (
  SELECT 1 FROM complaints
  WHERE title = 'Jalan berlubang' AND location = 'Jl. Melati'
);

INSERT INTO complaints
  (reporter_name, title, category, location, description, status, response)
SELECT
  'Mutiara Wahyuni', 'Sampah menumpuk', 'Kebersihan', 'Pasar Desa',
  'Sampah belum diangkut selama beberapa hari.',
  'Menunggu', ''
WHERE NOT EXISTS (
  SELECT 1 FROM complaints
  WHERE title = 'Sampah menumpuk' AND location = 'Pasar Desa'
);

INSERT INTO complaints
  (reporter_name, title, category, location, description, status, response)
SELECT
  'Mutiara Wahyuni', 'Lampu jalan mati', 'Fasilitas Umum', 'Gang Mawar',
  'Lampu penerangan jalan tidak menyala pada malam hari.',
  'Selesai', 'Lampu penerangan telah diperbaiki.'
WHERE NOT EXISTS (
  SELECT 1 FROM complaints
  WHERE title = 'Lampu jalan mati' AND location = 'Gang Mawar'
);

INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Menunggu', 'Laporan diterima.'
FROM complaints c
WHERE c.title = 'Jalan berlubang'
  AND c.location = 'Jl. Melati'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h WHERE h.complaint_id = c.id
  );
INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Diproses', response
FROM complaints c
WHERE c.title = 'Jalan berlubang'
  AND c.location = 'Jl. Melati'
  AND c.status = 'Diproses'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h
    WHERE h.complaint_id = c.id AND h.status = 'Diproses'
  );

INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Menunggu', 'Laporan diterima.'
FROM complaints c
WHERE c.title = 'Sampah menumpuk'
  AND c.location = 'Pasar Desa'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h WHERE h.complaint_id = c.id
  );

INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Menunggu', 'Laporan diterima.'
FROM complaints c
WHERE c.title = 'Lampu jalan mati'
  AND c.location = 'Gang Mawar'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h WHERE h.complaint_id = c.id
  );
INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Diproses', 'Petugas melakukan perbaikan.'
FROM complaints c
WHERE c.title = 'Lampu jalan mati'
  AND c.location = 'Gang Mawar'
  AND c.status = 'Selesai'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h
    WHERE h.complaint_id = c.id AND h.status = 'Diproses'
  );
INSERT INTO complaint_status_history (complaint_id, status, note)
SELECT id, 'Selesai', response
FROM complaints c
WHERE c.title = 'Lampu jalan mati'
  AND c.location = 'Gang Mawar'
  AND c.status = 'Selesai'
  AND NOT EXISTS (
    SELECT 1 FROM complaint_status_history h
    WHERE h.complaint_id = c.id AND h.status = 'Selesai'
  );
