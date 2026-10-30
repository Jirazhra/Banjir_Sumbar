# Panduan menjalankan aplikasi Banjir Sumbar

Panduan ini untuk menjalankan source lokal di Windows dengan Laragon, PHP, MySQL, Flutter, dan Chrome. Perintah di bawah memakai konfigurasi proyek yang diverifikasi: MySQL lokal pada port `3306`, API pada `127.0.0.1:8001`, serta Flutter Web pada `127.0.0.1:5000`.

## 1. Nyalakan MySQL Laragon

1. Buka Laragon.
2. Tekan **Start All** (atau nyalakan layanan MySQL dari menu Laragon).
3. Pastikan MySQL berstatus berjalan sebelum menyalakan backend.

## 2. Jalankan backend

Buka PowerShell pertama, lalu jalankan:

```powershell
Set-Location 'C:\projects\Banjir_Sumbar'

# Hapus proxy hanya dari sesi PowerShell ini agar request localhost tidak melewati proxy.
$proxyNames = 'HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'
foreach ($name in $proxyNames) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }

& 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' `
  -c backend/php-dev.ini `
  -S 127.0.0.1:8001 `
  -t backend/public
```

Biarkan jendela ini terbuka. `php-dev.ini` mengaktifkan ekstensi PHP yang diperlukan dan memakai path Laragon lokal. Jika versi/lokasi Laragon berbeda, sesuaikan path PHP dan path lokal di `backend/php-dev.ini`.

## 3. Jalankan Flutter Web di Chrome

Buka PowerShell kedua:

```powershell
Set-Location 'C:\projects\Banjir_Sumbar\frontend'
flutter pub get
flutter run -d chrome `
  --web-hostname 127.0.0.1 `
  --web-port 5000 `
  --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Tunggu sampai Flutter membuka Chrome. Jika Chrome tidak terbuka otomatis, buka alamat berikut:

- Aplikasi: [http://127.0.0.1:5000](http://127.0.0.1:5000)
- Pemeriksaan backend: [http://127.0.0.1:8001/health.php](http://127.0.0.1:8001/health.php)
- Pemeriksaan koneksi database backend: [http://127.0.0.1:8001/database-health.php](http://127.0.0.1:8001/database-health.php)

`health.php` memeriksa apakah API hidup. `database-health.php` memeriksa koneksi database. Respons sehat masing-masing HTTP 200; status API hidup saja belum membuktikan database terhubung.

## 4. Menghentikan dan membuka kembali

- Untuk menghentikan Flutter, pilih jendela PowerShell Flutter lalu tekan **Ctrl+C**.
- Untuk menghentikan backend, pilih jendela PowerShell PHP lalu tekan **Ctrl+C**.
- Setelah selesai memakai aplikasi, MySQL dapat dihentikan dari Laragon jika tidak sedang dipakai proses lain.
- Untuk membuka kembali, nyalakan MySQL, jalankan lagi perintah backend di terminal pertama, lalu perintah Flutter di terminal kedua. Jalankan backend lebih dahulu.

## 5. Masalah umum

### Server tidak aktif

Periksa jendela backend: proses PHP harus tetap berjalan dan tidak kembali ke prompt. Coba buka `health.php`. Jika tidak merespons, pastikan path PHP dan `backend/php-dev.ini` benar, lalu jalankan ulang backend.

### `database unavailable`

Pastikan MySQL Laragon berjalan. Buka `database-health.php`, lalu periksa bahwa `backend/config/config.local.php` tersedia dan konfigurasi lokal mengarah ke database yang memang sudah dibuat atau dipulihkan. Jangan menyalin kredensial ke dokumentasi, source yang dibagikan, atau Git.

### Port 8001 atau 5000 sudah dipakai

Hentikan aplikasi lama dengan **Ctrl+C** pada terminalnya, lalu coba kembali. Jika terminal lama tidak tersedia, periksa proses yang memiliki port sebelum menghentikannya; jangan menghentikan PID yang belum dikenali. Untuk konsistensi, gunakan port `8001` dan `5000` seperti perintah di atas. Jika port diubah, base URL API Flutter dan aturan CORS lokal harus disesuaikan juga.

### Pesan CORS atau gagal menghubungi API

Gunakan alamat loopback yang sama persis seperti perintah: Flutter `http://127.0.0.1:5000` dan API `http://127.0.0.1:8001`. Jangan membuka aplikasi melalui `file://` atau mencampur `localhost` dan `127.0.0.1` pada konfigurasi manual. Pastikan backend masih berjalan; setelah mengubah konfigurasi, jalankan ulang Flutter dan backend.

## 6. Menyiapkan laptop teman

Ada dua cara yang berbeda:

### Source baru

Paket source hanya membawa source dan aset aplikasi. Paket tersebut **tidak** membawa database, akun admin, unggahan, konfigurasi lokal, atau kunci enkripsi. Karena itu, mengekstrak source saja belum membuat data maupun akun tersedia. Laptop tujuan tetap memerlukan konfigurasi lokal, database dan migration yang sesuai, serta penyiapan akun/admin tersendiri. Data dokumen Volunteer lama tidak dapat didekripsi tanpa kunci asli.

### Pemulihan privat

Untuk memulihkan salinan lokal beserta database, konfigurasi/kunci asli, dan unggahan, ikuti [panduan pemulihan PowerShell](pemulihan-lokal-powershell.md) menggunakan paket pemulihan privat. Paket itu berisi data pribadi dan rahasia; simpan secara privat, jangan masukkan ke GitHub, Git, atau layanan berbagi. Pulihkan ke laptop/direktori/database baru dan jangan menimpa instalasi yang sudah berisi data.

Backup lokal terakhir berada di:

`C:\projects\_local_backups\Banjir_Sumbar_2026-10-29_214534`

Paket source dan paket pemulihan privat terpisah; rincian dan checksum ada di `README_BACKUP.txt` dan `SHA256SUMS.txt`. Backup tersebut sudah diperiksa kelengkapan dan checksum-nya. Restore uji terpisah juga sudah berhasil:

- Direktori uji: `C:\projects\_local_backups\Banjir_Sumbar_RestoreTest_20261029_221131\project`
- Database uji: `banjir_sumbar_restore_test_20261029_221131`
- Backend uji pada port `8002` sudah dihentikan; direktori dan database uji tetap tersimpan.

Hasil uji mencakup koneksi, jumlah tabel/record, dan dekripsi dokumen lokal. Uji restore tidak membuktikan sumber konten/data telah diverifikasi. Karena itu, panduan ini tidak menyatakan aplikasi siap operasional; verifikasi sumber data masih belum selesai. Pengujian Android/HP tetap ditunda.
