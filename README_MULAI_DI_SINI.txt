AI RIVER WATCH V2 -> PHP -> MYSQL (PROTOTIPE LOKAL)
===================================================
Ini ADD-ON, jangan mengganti V2 atau file aplikasi Fajira.

Salin folder/file dari paket ini ke lokasi yang sama di:
D:\Banjir_Sumbar\Banjir_Sumbar_Tim

1. Backup proyek atau commit dulu. Periksa git status sebelum menyalin.
2. Jalankan Laragon MySQL.
3. Jalankan migrasi dengan PHP 8.3.33:
   Set-Location 'D:\Banjir_Sumbar\Banjir_Sumbar_Tim'
   & 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' backend\bin\migrate-ai-river-watch.php
4. Buat kunci acak (satu kali) di PowerShell:
   $secret = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
   Simpan kunci ini di password manager lokal, JANGAN commit/share.
5. POWER SHELL BACKEND (terminal baru):
   $env:RIVER_WATCH_API_KEY = '<ISI_KUNCI_RAHASIA>'
   & 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' -c backend/php-dev.ini -S 127.0.0.1:8001 -t backend/public
   Catatan: jalankan dari root repo. Stop backend lama dahulu agar port 8001 bebas.
6. POWER SHELL BRIDGE (terminal baru):
   Set-Location 'D:\Banjir_Sumbar\Banjir_Sumbar_Tim'
   $env:RIVER_WATCH_API_KEY = '<KUNCI_YANG_SAMA>'
   .\.venv-riverwatch\Scripts\python.exe ai_river_watch\send_v2_to_backend.py
7. POWER SHELL V2 (terminal baru):
   Set-Location 'D:\Banjir_Sumbar\Banjir_Sumbar_Tim'
   .\.venv-riverwatch\Scripts\python.exe ai_river_watch\detect_clear_water_v2.py --camera --height-cm 18 --log-csv
   Mulai dengan botol KOSONG: R pilih ROI lalu B baseline, baru isi air.
8. TEST GET (browser lokal):
   http://127.0.0.1:8001/api/ai-river-watch.php
   Jika berhasil muncul JSON prototype_only=true dan latest berisi pengukuran terbaru.
   Fresh=false berarti data sudah >15 detik; angka terakhir bukan hasil live.

CATATAN:
* Endpoint hanya untuk localhost, bukan server publik.
* Data disimpan terpisah, tidak dapat memicu status siaga banjir resmi.
* V2 sengaja TIDAK diubah. Bridge hanya mengikuti CSV --log-csv dari V2.
* API key jangan ditaruh di Flutter/web ataupun GitHub.
* Periksa zona waktu laptop Asia/Jakarta dan sinkronkan jam Windows.
* Jangan menjalankan dua proses bridge sekaligus.
* Belum otomatis memperbarui UI Flutter: itu tahap berikutnya setelah API teruji.
