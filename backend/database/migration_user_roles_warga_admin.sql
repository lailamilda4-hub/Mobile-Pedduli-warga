USE peduliwarga;

UPDATE users
SET role = 'Warga'
WHERE role = 'Petugas';

ALTER TABLE users
  MODIFY COLUMN role ENUM('Warga', 'Admin') NOT NULL DEFAULT 'Warga';
