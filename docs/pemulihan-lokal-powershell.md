# Pemulihan lokal Banjir Sumbar dengan PowerShell

Panduan ini memakai dua arsip bertanggal: arsip source untuk dibagikan dan arsip pemulihan privat. Arsip privat berisi ekspor `banjir_sumbar`, `config.local.php` dengan kunci enkripsi asli, serta unggahan lokal; perlakukan arsip itu sebagai data rahasia. Jangan unggah ke GitHub, cloud, atau layanan berbagi.

## 1. Siapkan laptop

- Pasang Laragon dengan PHP yang memiliki `pdo_mysql`, `fileinfo`, `mbstring`, `curl`, dan `openssl`, serta MySQL yang kompatibel. Project ini tidak memakai `composer.json`/vendor.
- Pasang Flutter SDK dan Chrome.
- Buat folder proyek baru yang kosong, misalnya `C:\projects\Banjir_Sumbar`. Jangan ekstrak ke proyek yang sudah berisi data.
- Ekstrak arsip source ke folder tersebut. Ekstrak arsip pemulihan privat ke folder kerja privat sementara di komputer itu, bukan ke Git atau folder yang akan dibagikan.

Contoh:

```powershell
$ProjectRoot = 'C:\projects\Banjir_Sumbar'
$PrivateRoot = 'C:\local-private\Banjir_Sumbar_Restore'
if (Test-Path -LiteralPath $ProjectRoot) { throw 'Pilih folder proyek baru yang belum ada.' }
if (Test-Path -LiteralPath $PrivateRoot) { throw 'Pilih folder privat baru yang belum ada.' }
New-Item -ItemType Directory -Path $ProjectRoot, $PrivateRoot | Out-Null
Expand-Archive -LiteralPath 'C:\path\Banjir_Sumbar_Source.zip' -DestinationPath $ProjectRoot
Expand-Archive -LiteralPath 'C:\path\Banjir_Sumbar_Restore_Private.zip' -DestinationPath $PrivateRoot
```

## 2. Pulihkan konfigurasi, storage, dan database

Salin konfigurasi privat dan storage ke proyek baru. Jangan membuat kunci Volunteer pengganti: dokumen yang sudah tersimpan hanya dapat didekripsi dengan `volunteer_encryption_key` yang sama.

```powershell
$PrivateProject = Join-Path $PrivateRoot 'restore'
Copy-Item -LiteralPath (Join-Path $PrivateProject 'backend\config\config.local.php') `
  -Destination (Join-Path $ProjectRoot 'backend\config\config.local.php')
$StorageDestination = Join-Path $ProjectRoot 'backend\storage'
if (Test-Path -LiteralPath $StorageDestination) { throw 'Storage tujuan sudah ada; hentikan dan periksa isinya.' }
Copy-Item -LiteralPath (Join-Path $PrivateProject 'backend\storage') `
  -Destination $StorageDestination -Recurse
```

Konfigurasi hasil salin berisi kunci enkripsi asli dan kredensial MySQL mesin sumber. Sesuaikan hanya bagian host, port, nama pengguna, dan password database agar sesuai dengan MySQL laptop tujuan; pertahankan nilai kunci enkripsinya. Simpan perubahan secara lokal, jangan commit.

Ekspor database berada di `restore\database\banjir_sumbar.sql`. File tersebut membuat/memilih database bernama `banjir_sumbar`; gunakan akun MySQL yang berhak membuat database. Buat file opsi MySQL sementara di folder privat dengan format berikut, isi nilai sesuai konfigurasi lokal, lalu batasi akses file itu untuk akun Windows Anda:

```ini
[client]
host=127.0.0.1
port=3306
user=ISI_LOKAL
password=ISI_LOKAL
```

Jalankan Laragon MySQL, lalu dari PowerShell buka MySQL client Laragon. Opsi file harus menjadi argumen pertamanya:

```powershell
$Mysql = 'D:\laragon\bin\mysql\mysql-8.4.3-winx64\bin\mysql.exe'
$MysqlOptions = 'C:\local-private\banjir-sumbar-mysql.cnf'
& $Mysql "--defaults-extra-file=$MysqlOptions"
```

Pada prompt MySQL, impor dump menggunakan jalur absolut (gunakan garis miring `/`):

```text
SOURCE C:/local-private/Banjir_Sumbar_Restore/restore/database/banjir_sumbar.sql;
exit
```

Pastikan database tujuan baru/kosong sebelum impor. Jangan mengimpor dump ini ke database aktif yang berisi data lain. Setelah impor, hapus file opsi MySQL sementara dan folder ekstraksi privat setelah memastikan pemulihan yang diperlukan selesai.

## 3. Sesuaikan Laragon dan jalankan aplikasi

`backend\php-dev.ini` memuat beberapa path absolut Laragon. Jika Laragon terpasang di lokasi atau versi PHP lain, sesuaikan `extension_dir` dan `curl.cainfo` ke instalasi tujuan. Dari root proyek, jalankan backend di satu jendela PowerShell:

```powershell
$Php = 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe'
& $Php -c backend/php-dev.ini -S 127.0.0.1:8001 -t backend/public
```

Di jendela PowerShell lain, unduh dependency Flutter dari lockfile dan jalankan Web:

```powershell
Set-Location (Join-Path $ProjectRoot 'frontend')
flutter pub get
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 5000 `
  --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Sebelum memakai data Volunteer, pastikan backend terhubung ke database hasil pemulihan dan key yang sama tersedia secara lokal. Jangan menguji pemulihan pertama kali dengan menimpa proyek/database yang sedang dipakai.
