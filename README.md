# PeduliWarga

Aplikasi Flutter untuk Android dan web dengan API PHP dan database MySQL. Fitur yang tersedia: registrasi/login berbasis token, pengaduan milik warga, foto bukti, riwayat status, pengelolaan status laporan oleh admin, rekap, dan pengelolaan akun.

## Prasyarat

- Flutter SDK dan Android Studio/Android SDK untuk menjalankan aplikasi Android.
- PHP 8.1 atau lebih baru dengan ekstensi `pdo_mysql`, `fileinfo`, dan `mbstring`.
- MySQL 8 atau MariaDB yang mendukung InnoDB dan `utf8mb4`.
- XAMPP dapat dipakai untuk pengembangan lokal.

## Setup baru dengan XAMPP

1. Jalankan **Apache** dan **MySQL** dari XAMPP.
2. Buka `http://localhost/phpmyadmin`, pilih **Import**, lalu impor `backend/database/schema.sql`. Skema ini membuat database `peduliwarga` beserta tabel akun, token, laporan, dan riwayat.
3. Jika root MySQL memakai password, atur variabel lingkungan `PEDULIWARGA_DB_PASSWORD` di terminal yang akan menjalankan API. Opsional: atur `PEDULIWARGA_DB_HOST`, `PEDULIWARGA_DB_PORT`, `PEDULIWARGA_DB_NAME`, dan `PEDULIWARGA_DB_USER`.
4. Buat akun admin pertama dari terminal backend:

   ```powershell
   Set-Location 'D:\PeduliWarga_Flutter_VSCode\peduliwarga_flutter\backend'
   php .\create_admin.php
   ```

   Isi nama, email, dan password admin (minimal 8 karakter) saat diminta. Registrasi publik hanya dapat membuat akun warga. Peran pengguna hanya **Warga** dan **Admin**.
5. Jalankan API di terminal yang tetap terbuka:

   ```powershell
   Set-Location 'D:\PeduliWarga_Flutter_VSCode\peduliwarga_flutter\backend'
   php -S 0.0.0.0:8000 -t public router.php
   ```

   Buka `http://127.0.0.1:8000/api/health`. Respons sukses memuat `status: ok` dan `database: connected`. Foto laporan dan foto bukti penyelesaian disimpan di `backend/storage/complaints`, di luar document root. PHP perlu izin menulis di direktori tersebut. Atur `PEDULIWARGA_UPLOAD_DIR` untuk memakai lokasi private lain.
6. Di terminal kedua, jalankan aplikasi Flutter:

   ```powershell
   Set-Location 'D:\PeduliWarga_Flutter_VSCode\peduliwarga_flutter'
   flutter pub get
   flutter run -d chrome --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
   ```

   Untuk Android Emulator, gunakan `http://10.0.2.2:8000/api`. Untuk ponsel fisik dan web di jaringan lokal, ganti `127.0.0.1` dengan IP komputer yang dapat dijangkau ponsel, izinkan port API di firewall lokal, dan gunakan:

   ```powershell
   flutter run -d <perangkat> --dart-define=API_BASE_URL=http://ALAMAT-IP-KOMPUTER:8000/api
   ```

   Koneksi HTTP hanya untuk pengembangan lokal. Rilis harus memakai HTTPS, konfigurasi origin web yang sesuai melalui `PEDULIWARGA_ALLOWED_ORIGINS` (pisahkan beberapa origin dengan koma), batas ukuran unggah PHP yang memadai (`upload_max_filesize` dan `post_max_size`), serta web server produksi—jangan publikasikan server bawaan `php -S`.

## Membuka Flutter Web lewat ngrok

Untuk membagikan aplikasi web dan API melalui satu alamat ngrok:

1. Jalankan ngrok ke port `8000` dan catat alamat HTTPS yang diberikan, misalnya `https://contoh.ngrok-free.dev`:

   ```powershell
   ngrok http 8000
   ```

2. Dari folder proyek, buat build web. API otomatis memakai origin halaman web saat `API_BASE_URL` tidak ditentukan:

   ```powershell
   flutter build web --release
   ```

3. Jalankan PHP dari terminal backend. Ganti alamat pada variabel origin dengan alamat HTTPS ngrok milikmu (tanpa garis miring di akhir):

   ```powershell
   Set-Location 'D:\PeduliWarga_Flutter_VSCode\peduliwarga_flutter\backend'
   $env:PEDULIWARGA_ALLOWED_ORIGINS = 'https://contoh.ngrok-free.dev'
   php -S 0.0.0.0:8000 -t ..\build\web .\router.php
   ```

4. Buka alamat HTTPS ngrok tersebut di device lain. Halaman aplikasi ada di `/`, sedangkan API dapat dites di `/api/health`. Backend mengenali origin HTTPS yang diteruskan oleh agent ngrok lokal; bila memakai proxy lain, set `PEDULIWARGA_ALLOWED_ORIGINS` ke origin HTTPS yang tepat (tanpa garis miring di akhir). Terminal ngrok dan PHP harus tetap berjalan; MySQL juga harus aktif.

Jika alamat ngrok berubah, perbarui `PEDULIWARGA_ALLOWED_ORIGINS` lalu jalankan ulang PHP. Perintah ini untuk pengembangan saja; jangan publikasikan server bawaan PHP untuk produksi.

## Akun dan hak akses

- Warga membuat akun melalui menu **Daftar**, lalu masuk menggunakan email dan password. Token sesi disimpan di penyimpanan aman perangkat.
- Form registrasi publik hanya membuat akun **Warga**. Admin dapat membuat akun dengan peran **Warga** atau **Admin** melalui **Dashboard → Manajemen pengguna**.
- Admin awal dibuat melalui script CLI, sehingga endpoint publik tidak dapat menaikkan hak akses.
- Warga hanya melihat pengaduan miliknya. Admin melihat semua laporan dan dapat mengubah status serta catatan.
- Admin tidak dapat mengubah akun sendiri atau menonaktifkan/menurunkan peran admin terakhir yang aktif.
- Login membutuhkan koneksi API dan MySQL. Sesi berlaku 30 hari; setelah kedaluwarsa, pengguna perlu masuk kembali.

## Endpoint API

Seluruh endpoint kecuali `GET /api/health`, `POST /api/auth/register`, dan `POST /api/auth/login` memerlukan header `Authorization: Bearer <token>`.

| Metode | Rute | Fungsi |
|---|---|---|
| `GET` | `/api/health` | Memeriksa API dan koneksi MySQL |
| `POST` | `/api/auth/register` | Membuat akun warga dan sesi |
| `POST` | `/api/auth/login` | Masuk dan membuat sesi |
| `GET` | `/api/auth/me` | Memeriksa sesi aktif |
| `POST` | `/api/auth/logout` | Menghapus sesi aktif |
| `GET` | `/api/complaints` | Daftar laporan sesuai hak akses |
| `GET` | `/api/complaints/{id}` | Detail laporan |
| `GET` | `/api/complaints/{id}/photo` | Mengambil foto bukti dengan autentikasi |
| `GET` | `/api/complaints/{id}/completion-photo` | Mengambil foto bukti penyelesaian dengan autentikasi |
| `POST` | `/api/complaints` | Membuat laporan; `multipart/form-data`, foto opsional maksimal 5 MB |
| `PATCH` | `/api/complaints/{id}/status` | Admin mengubah status dan catatan |
| `POST` | `/api/complaints/{id}/status` | Admin mengubah status dengan `multipart/form-data`; foto bukti penyelesaian opsional maksimal 5 MB, hanya untuk status `Selesai` |
| `GET` | `/api/admin/users` | Admin melihat akun |
| `POST` | `/api/admin/users` | Admin membuat akun warga/admin |
| `PATCH` | `/api/admin/users/{id}` | Admin mengubah peran atau menonaktifkan akun |

Database yang sudah berisi tabel versi lama perlu dimigrasikan **satu kali** melalui phpMyAdmin dengan mengimpor `backend/database/migration_auth_and_photos.sql`; buat cadangan database sebelum migrasi. Untuk database baru, cukup impor `schema.sql` dan jangan jalankan migrasi tersebut.

Database yang sudah memakai skema autentikasi dan foto laporan perlu menjalankan `backend/database/migration_completion_photo.sql` **satu kali** agar kolom foto penyelesaian tersedia. Database baru yang dibuat dari `schema.sql` tidak memerlukan migrasi ini.

Jika skema autentikasi sudah dipasang dan database masih memiliki peran **Petugas**, cadangkan database lalu jalankan `backend/database/migration_user_roles_warga_admin.sql` satu kali. Akun Petugas lama diubah menjadi Warga, bukan Admin. Database baru yang dibuat dari `schema.sql` tidak memerlukan migrasi peran ini.

## Pengujian

```powershell
flutter analyze
flutter test
php -l .\backend\public\index.php
php -l .\backend\create_admin.php
```

Tes Flutter memverifikasi model dan pertukaran API. Uji integrasi nyata memerlukan MySQL serta API berjalan; buka `GET /api/health`, registrasikan warga, kirim pengaduan dengan foto, ubah status menggunakan akun admin, lalu periksa riwayat dan kontrol admin. Pastikan ukuran unggah dan direktori penyimpanan foto benar sebelum mencoba unggahan.
