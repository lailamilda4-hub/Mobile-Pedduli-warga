USE peduliwarga;

ALTER TABLE complaints
  ADD COLUMN completion_photo_path VARCHAR(100) NULL AFTER photo_path;
