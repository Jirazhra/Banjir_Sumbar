# API Laporan Masyarakat

## Peringatan dalam aplikasi

Peringatan pada tahap ini adalah pesan editorial yang dibuat admin dan dibaca pengguna di dalam aplikasi. Ini **bukan push notification**; belum ada token perangkat, FCM, notifikasi lokal, atau layanan pengiriman. Preferensi switch di Pengaturan tetap tersimpan lokal dan tidak mendaftarkan/mengirim push. Peringatan tidak dibuat otomatis dari data muka air, data latihan, prakiraan cuaca, atau laporan masyarakat.

Tabel `alert_announcements` dibuat kosong oleh migration `014_create_alert_announcements.sql`; migrasi tidak mengubah data lain. Jalankan `php backend/bin/migrate-alert-announcements.php` setelah tabel admin dan pos tersedia. Field admin: `title` (maks. 180), `message` (maks. 10000), `region_name` (opsional, maks. 180), `station_id` (opsional, harus menunjuk pos yang ada), `source_name` (wajib, maks. 180), `status` (`draft`/`published`) dan `is_active` (boolean). Waktu publikasi dan pembaruan berasal dari server dalam UTC dan disajikan sebagai WIB. Draft dan peringatan nonaktif tidak pernah disertakan pada endpoint publik.

| Metode dan URL | Fungsi |
|---|---|
| `GET /api/alerts.php` | Daftar maksimal 100 peringatan dengan status `published` dan aktif, terbaru lebih dulu. Daftar kosong berupa `alerts: []`. |
| `GET /api/alerts/detail.php?id=<id>` | Detail peringatan yang diterbitkan dan aktif; draft/nonaktif mengembalikan 404. |
| `GET /api/admin/alerts.php` | Daftar admin seluruh draft/terbit dan aktif/nonaktif; wajib Bearer admin. |
| `POST /api/admin/alerts.php` | Membuat peringatan; wajib Bearer admin. Status terbit saat dibuat langsung mencatat waktu publikasi server. |
| `POST /api/admin/alerts/update.php` | Memperbarui isi/status/aktif peringatan; wajib Bearer admin. Mengubah draft ke terbit mencatat waktu publikasi baru; menonaktifkan tidak menghapus record. |

## Daerah terdampak per pos

Daerah terdampak dicatat secara manual oleh admin untuk satu pos pemantauan. Tidak ada penentuan otomatis dari ambang muka air, jarak, atau laporan masyarakat. Tidak ada data awal yang dibuat oleh migrasi. Setiap entri menyimpan nama wilayah, keterangan kondisi, sumber informasi, dan waktu pembaruan dari server (ditampilkan dengan offset WIB). Bila belum ada entri, API mengembalikan `areas: []` dan aplikasi menampilkan keterangan kosong.

| Metode dan URL | Fungsi |
|---|---|
| `GET /api/stations/affected-areas.php?station_id=<id>` | Daftar informasi tersimpan untuk pos aktif terpilih. Respons berisi `areas[]` dengan `id`, `station_id`, `area_name`, `condition_description`, `source_name`, `updated_at`. |
| `GET /api/admin/station-affected-areas.php?station_id=<id>` | Daftar pada panel admin; wajib Bearer admin. |
| `POST /api/admin/station-affected-areas.php` | Tambah entri; wajib Bearer admin. Body: `station_id`, `area_name` (1–180 karakter), `condition_description` (1–4000), `source_name` (1–180). Berhasil `201` dengan `area`. |
| `POST /api/admin/station-affected-areas/update.php` | Perbarui entri pada pos yang sama; wajib Bearer admin. Body juga memuat `id`; berhasil `200` dengan `area`. |

Migration `013_create_station_affected_areas.sql` menambahkan tabel kosong yang terikat FK ke `monitoring_stations`; penghapusan pos yang masih punya informasi terkait ditolak oleh FK. Migration tidak mengubah data lama. Jalankan `php backend/bin/migrate-station-affected-areas.php` setelah migration monitoring. Informasi hanya dapat diubah admin dan tidak menyediakan penghapusan diam-diam; entri tidak hilang saat formulir atau tab ditutup.

## Prakiraan cuaca BMKG

Backend mengambil JSON langsung hanya dari endpoint resmi tetap BMKG `https://api.bmkg.go.id/publik/prakiraan-cuaca?adm4=<kode>`; Flutter tidak menerima URL sumber dan tidak menghubungi BMKG langsung. Dokumentasi yang digunakan: [Data Prakiraan Cuaca Terbuka BMKG](https://data.bmkg.go.id/prakiraan-cuaca/) dan contoh pengolahan resmi [infoBMKG/data-cuaca](https://github.com/infoBMKG/data-cuaca). BMKG menyatakan cakupan kelurahan/desa, tiga hari, delapan slot per hari (tiap tiga jam), pembaruan dua kali sehari, batas 60 permintaan/menit/IP, serta kewajiban atribusi. Parameter yang dipakai: `local_datetime` (waktu setempat), `weather`/`weather_desc`, `t` °C, `hu` %, `ws` km/jam, `wd`, `tcc` %, `vs_text`, dan `analysis_date` (UTC). Semua waktu disimpan/ditampilkan dengan offset WIB.

| Metode dan URL | Fungsi |
|---|---|
| `GET /api/weather-locations.php` | Daftar 19 kabupaten/kota Sumbar. `?parent_code=<kode>` menghasilkan kecamatan atau desa/kelurahan; `?code=<kode-desa>` menghasilkan rantai lokasi lengkap. |
| `GET /api/weather-forecast.php?code=<kode-desa>` | Hanya menerima kode desa/kelurahan Sumbar yang terdaftar dan meminta prakiraan untuk satu kode terpilih. BMKG HTTP 404 dikembalikan sebagai pesan lokasi belum dilayani. |

Pilihan awal tetap Kelurahan Belakang Pondok, Kecamatan Padang Selatan, Kota Padang (`13.71.01.1001`). `backend/data/west-sumatra-weather-locations.json` kini memuat seluruh 12 kabupaten, 7 kota, 179 kecamatan, dan 1.265 desa/kelurahan dari sumber yang kode ADM4-nya dicocokkan dengan versi 2022 yang dirujuk BMKG. Versi sumber, checksum, jumlah, dan batas klaim ketersediaan prakiraan dicatat di [Referensi kode lokasi prakiraan BMKG](weather-location-data.md).

Cache berada di `backend/storage/weather-cache`, satu file terkunci per kode, TTL enam jam (BMKG memperbarui sumber dua kali sehari). Saat upstream gagal, cache lama hanya disajikan jika masih memiliki slot masa depan; respons diberi `stale: true` dan waktu `fetched_at` asli. Slot lampau dibuang. Tanpa cache layak pakai, API mengembalikan HTTP 502 tanpa nilai pengganti. Kartu hari di Beranda/halaman prakiraan merangkum rentang minimum–maksimum suhu slot hari itu dan menggunakan slot terdekat pukul 12.00 WIB sebagai ikon/perwakilan; label waktu perwakilan ditampilkan. Pemilihan slot jam memperbarui kartu detail. Ini ringkasan slot, bukan kondisi rata-rata sepanjang hari. Nilai nol dipertahankan.

Tes backend tanpa jaringan: `php backend/bin/test-weather-api.php`. Tidak ada migration/database untuk cuaca. Dari root proyek, jalankan backend pada port 8001 menggunakan PHP Laragon dan hilangkan proxy lokal yang tidak valid dari lingkungan proses:

```powershell
$envNames = 'HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','http_proxy','https_proxy','all_proxy'
foreach ($name in $envNames) { Remove-Item "Env:$name" -ErrorAction SilentlyContinue }
& 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' -c backend/php-dev.ini -S 127.0.0.1:8001 -t backend/public
```

Di terminal lain, jalankan Flutter memakai base URL bersama:

```powershell
cd frontend
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 5000 --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Untuk Android fisik setelah `adb reverse tcp:8001 tcp:8001`, gunakan:

```powershell
cd frontend
flutter run --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Android emulator umumnya memerlukan alamat host `10.0.2.2:8001` sebagai nilai `REPORTS_API_BASE_URL`.

## Donasi

Migration `011_create_donations.sql` membuat tabel kampanye, konfigurasi rekening, konfirmasi, riwayat pemrosesan, dan pembatasan percobaan. Migration tidak menghapus tabel/data serta tidak membuat rekening bawaan. Jalankan setelah migration admin-auth dan Volunteer (yang menyediakan enkripsi AES-GCM untuk data kontak):

```powershell
php backend/bin/migrate-donations.php
```

Nominal dikirim dan disimpan sebagai bilangan rupiah bulat (`BIGINT`); pemformatan tampilan tidak mengubah nilainya.

| Metode dan URL | Akses | Fungsi |
|---|---|---|
| `GET /api/donation-campaigns.php` | Publik | Kampanye terbit yang masih dalam periode. `total_verified_rupiah` hanya menjumlah konfirmasi `verified`. |
| `GET /api/donation-campaigns/detail.php?id=<campaign-id>` | Publik | Detail kampanye dan rekening tujuan yang sudah diisi admin; rekening bernilai `null` sampai dikonfigurasi. |
| `POST /api/donation-confirmations.php` | Publik, multipart | Mengirim konfirmasi dan bukti transfer. Respons `201` berstatus `pending` (Menunggu Verifikasi), bukan bukti pembayaran berhasil. Maksimal 5 pengiriman per alamat dalam 15 menit. |
| `GET /api/admin/donation-campaigns.php` | Bearer | Daftar semua kampanye untuk admin. `POST` membuat kampanye. |
| `POST /api/admin/donation-campaigns/update.php` | Bearer | Memperbarui kampanye menggunakan ID server. |
| `GET` / `POST /api/admin/donation-payment-config.php` | Bearer | Membaca atau menyimpan satu konfigurasi rekening; server tidak membuat rekening default. |
| `GET /api/admin/donations.php` | Bearer | Daftar konfirmasi, riwayat, dan data donatur untuk admin. |
| `POST /api/admin/donations/review.php` | Bearer | Mengubah konfirmasi pending satu kali menjadi `verified` atau `rejected`. Request kedua menghasilkan `409`. |
| `GET /api/admin/donation-proof.php?id=<donation-id>` | Bearer | Mengirim bukti transfer privat dengan `Cache-Control: no-store`. |

Payload konfirmasi memakai `campaign_id`, `amount_rupiah` (digit bilangan bulat positif), `donor_name` (boleh kosong jika anonim), `donor_contact` (opsional), `is_anonymous` (`0`/`1`), serta file `proof` JPEG/PNG/WebP maksimal 5 MiB. Status dan ID dibuat server. Nama dan kontak dienkripsi; API publik tidak mengembalikan PII atau URL bukti. File bukti tersimpan di luar web root. Hanya daftar admin ber-Bearer yang mengembalikan PII, dan endpoint bukti memeriksa sesi admin.

Review memakai transaksi dan row lock agar request yang bersamaan tidak menggandakan perubahan. Riwayat pemrosesan menyimpan status lama/baru, alasan penolakan, admin, dan waktu. Total kampanye memakai hanya status `verified`, jadi konfirmasi pending/ditolak tidak ikut terkumpul.

Tes integrasi backend memakai kampanye, pendaftar, dan gambar berlabel `DATA UJI`, lalu menghapus record, file, dan sesi sementara:

```powershell
php backend/bin/test-donations-api.php
```

Jalankan backend di `http://127.0.0.1:8001` terlebih dahulu. Flutter memakai `REPORTS_API_BASE_URL` (nama define lama yang juga dipakai API Donasi); untuk web gunakan hostname `127.0.0.1` dan port `5000` agar CORS cocok:

```powershell
cd frontend
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 5000 --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Untuk Android fisik dengan `adb reverse tcp:8001 tcp:8001`, jalankan app dengan `--dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001`.

## Kegiatan

Migration `010_create_activities.sql` membuat tabel dokumentasi kegiatan tanpa mengubah data lain. `volunteer_program_id` opsional dan hanya menerima program Volunteer terbit. Tidak ada data kegiatan atau foto seed otomatis.

| Endpoint | Akses | Perilaku |
|---|---|---|
| `GET /api/activities.php` | Publik | Daftar kegiatan terbit saja, urut tanggal pelaksanaan terbaru. |
| `GET /api/activities/detail.php?id=<activity-id>` | Publik | Detail kegiatan terbit dengan ID server. Draft dan ID tidak valid menghasilkan 404. |
| `GET /api/activity-image.php?id=<activity-id>` | Publik untuk kegiatan terbit; Bearer untuk draft | Menyajikan foto unggahan JPEG/PNG/WebP. |
| `GET /api/admin/activities.php` | Bearer | Daftar semua kegiatan, termasuk draft. |
| `POST /api/admin/activities.php` | Bearer | Membuat dokumentasi kegiatan. |
| `POST /api/admin/activities/update.php` | Bearer | Mengubah dokumentasi dengan ID server. |

Field tulis: `title` (1–180), `summary` (1–600), `content` (1–60000), `location` (1–240), `event_date` (tanggal ISO-8601; disimpan UTC dan dikembalikan dengan offset WIB), `source_name` (1–180), `organizer` opsional (maks. 180), `volunteer_program_id` opsional, `image_url` opsional URL absolut http/https, serta `status` `draft` atau `published`. Foto dapat dikirim sebagai multipart `image` JPEG/PNG/WebP maksimal 5 MB. Upload memakai pola aman yang sama dengan Berita/Volunteer; file disimpan di `backend/storage/activities`, bukan web root. Validasi mengembalikan HTTP 422 dengan `errors` per field. Endpoint pengelolaan dan gambar draft mewajibkan Bearer admin; HTTP 401 berarti sesi kedaluwarsa. API publik tidak mengirim informasi pendaftar Volunteer.

Jalankan migration setelah migration Admin dan Volunteer:

```powershell
php backend/bin/migrate-activities.php
```

Tidak tersedia seed kegiatan nyata. Untuk uji admin, gunakan konten yang secara jelas berlabel `DATA UJI` lalu hapus record uji tersebut setelah verifikasi.

## Berita terkini

Berita disimpan di tabel `news_articles` dari migration `006_create_news.sql`. Migration `007_news_image_uploads.sql` menambahkan metadata unggahan gambar dan menjadikan `image_url` nullable untuk berita yang memakai gambar unggahan. URL lama tetap disimpan; migration tidak menghapus record atau data. Tidak ada berita seed otomatis. URL gambar harus menunjuk file gambar langsung (bukan halaman artikel); URL artikel adalah tautan halaman sumber.

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `GET /api/news.php?page=1&per_page=12` | Tidak | Daftar berita terbit saja, terbaru terbit dahulu; `per_page` 1–50. Respons menambahkan `page`, `per_page`, `total`, dan `has_more`. |
| `GET /api/news-image.php?id=<news-id>` | Tidak untuk berita terbit; Bearer untuk draft | Menyajikan unggahan gambar berita. Draft tidak dibuka untuk publik. |
| `GET /api/admin/news.php` | Bearer | Daftar seluruh berita admin, termasuk draft. |
| `POST /api/admin/news.php` | Bearer | Membuat draft atau berita terbit; ID dibuat server. |
| `POST /api/admin/news/update.php` | Bearer | Memperbarui field dan status menurut ID. |

Item berisi `id`, `title`, `summary`, `image_url`, `source_name`, `article_url`, `status`, dan `published_at`. `title` wajib 1–180 karakter; `summary` 1–600; `source_name` 1–120. `article_url` wajib URL absolut http/https. Untuk gambar, admin dapat mengisi `image_url` absolut http/https atau mengirim multipart field `image` (JPEG/PNG/WebP, maksimal 5 MB). Unggahan disimpan di `backend/storage/news` di luar web root; API mengembalikan URL `/api/news-image.php?id=...`. Backend mengulang validasi; pelanggaran mengembalikan HTTP 422 dengan `errors` berkunci nama field. Respons 401 menandakan sesi admin berakhir. Detail kesalahan server dicatat di log backend.

Pilih **Kelola Berita** pada admin untuk mengisi URL gambar langsung (dengan preview) atau mengunggah gambar, mengatur metadata, dan memilih Draft/Terbit. Jika preview sumber eksternal gagal, aplikasi menampilkan error dan menyediakan unggah sebagai alternatif; aplikasi tidak mem-proxy URL eksternal. Beranda memakai halaman pertama dari API. **Lihat Berita Lainnya** membuka daftar terbit dengan tombol muat lebih banyak dan tarik untuk muat ulang. Kartu Berita Terkini tetap dalam strip horizontal. Klik kartu dari Beranda maupun daftar membuka `article_url` asli melalui `url_launcher` (tab baru di Web, browser eksternal di Android); bila launcher gagal, UI menawarkan salin tautan. Nama sumber selalu terlihat.

Migration dan tes API backend:

```powershell
$php = 'C:\xampp\php\php.exe'
& $php backend/bin/migrate-news.php
& $php backend/bin/migrate-news-images.php
& $php backend/bin/test-news-api.php
```
## Volunteer dan pendaftaran

Migration `database/migrations/008_create_volunteer.sql` menambahkan `volunteer_programs`, `volunteer_registrations`, dan `volunteer_submission_limits`. Migration tidak menghapus tabel atau data lain dan tidak membuat program contoh. Migration `009_encrypt_volunteer_pii.sql` memperbesar kolom ciphertext dan kolom hash kontak; `backend/bin/migrate-volunteer-privacy.php` mengenkripsi data pendaftar yang sudah tersimpan sebelum fitur dipakai. Kunci AES-256-GCM disimpan di `backend/config/config.local.php` sebagai 64 karakter hex, terpisah dari MySQL. Salin contoh key setting dari `config.example.php` dan buat secret acak khusus untuk tiap deployment. Kehilangan kunci akan membuat data pendaftar tidak dapat dibaca.

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `GET /api/volunteer-programs.php` | Tidak | Hanya program berstatus `published`. |
| `GET /api/volunteer-programs/detail.php?id=<program-id>` | Tidak | Detail program terbit. |
| `POST /api/volunteer-registrations.php` | Tidak | Menerima pendaftaran untuk program terbit yang status pendaftarannya `open`. Maksimal 5 percobaan per IP dalam 15 menit. |
| `GET /api/admin/volunteer-programs.php` | Bearer | Daftar semua program termasuk draft. |
| `POST /api/admin/volunteer-programs.php` | Bearer | Membuat program. Gambar dapat berupa URL http/https atau multipart `image` JPEG/PNG/WebP maksimal 5 MB. |
| `POST /api/admin/volunteer-programs/update.php` | Bearer | Mengedit field program, status publikasi, dan status pendaftaran. |
| `GET /api/admin/volunteer-registrations.php` | Bearer + kewenangan `volunteer.manage` | Daftar pendaftar; `?id=<registration-id>` mengambil PII, status, riwayat, dan metadata dokumen. |
| `POST /api/admin/volunteer-registrations.php` | Bearer + kewenangan `volunteer.manage` | Mengubah status lewat transisi yang ditetapkan dalam `volunteer_status_management.md`. |
| `GET /api/admin/volunteer-documents.php?id=<document-id>` | Bearer + kewenangan `volunteer.manage` | Mengirim bytes dokumen privat setelah pemeriksaan izin. Token hanya melalui header Authorization. |
| `GET /api/volunteer-image.php?id=<program-id>` | Publik untuk program terbit; Bearer untuk draft | Menyajikan gambar upload program. |

Endpoint dokumen menerima preflight CORS `OPTIONS` tanpa autentikasi agar browser dapat memeriksa header `Authorization`; permintaan `GET` tetap wajib membawa Bearer token dan melewati pemeriksaan `volunteer.manage`. Pratinjau Flutter menggunakan bytes dari respons berautentikasi, bukan membuka URL privat secara langsung.

Pendaftaran menerima `program_id`, `full_name`, `place_of_birth`, `date_of_birth` (`YYYY-MM-DD`), `whatsapp`, `email`, `domicile`, `social_media`, `skills`, `motivation`, dan `consent`. Permintaan boleh berupa JSON tanpa berkas atau `multipart/form-data` dengan payload pada field teks yang sama. Berkas opsional memakai field `doc_ktp`, `doc_student_card`, `doc_guardian_permission`, dan `doc_health_certificate`; hanya PDF/JPEG/PNG, maksimal 5 MiB per berkas dan 20 MiB total. Server memvalidasi tanggal dan isi berkas, mengunci status program saat menyimpan, mencegah kontak email atau nomor yang sama mendaftar dua kali untuk program yang sama, dan membatasi percobaan berulang. Respons sukses HTTP 201 berarti pendaftaran diterima untuk ditinjau, bukan otomatis diterima sebagai relawan. PII dienkripsi AES-256-GCM di database; nilai kontak untuk pemeriksaan duplikat disimpan sebagai HMAC. Dokumen menggunakan AES-256-GCM di `backend/storage/volunteer-private`, di luar document root. API publik hanya menyediakan program terbit; pendaftar dan PII hanya melalui endpoint admin dengan izin khusus.

Field identitas PII di migration 016 nullable agar data lama tetap terbaca. Berkas tidak diwajibkan sementara. Rujukan dan ketidakpastian BRD tercatat di `volunteer_identity_documents.md`.

Admin yang ditunjuk untuk Volunteer memilih tab **Kelola Volunteer** untuk mengelola program dan melihat daftar/detail pendaftar. Akses PII/status/dokumen memakai permission khusus; menjalankan `backend/bin/grant-volunteer-access.php --admin-id=<ID> --granted-by-admin-id=<ID>` memberi permission hanya kepada admin tersebut. Form pendaftaran publik dapat digunakan tanpa login. Jika endpoint admin mengembalikan 401, aplikasi meminta admin login kembali. Jalankan migrasi berurutan:

```powershell
$php = 'C:\xampp\php\php.exe'
& $php backend/bin/migrate-volunteer.php
& $php backend/bin/migrate-volunteer-privacy.php
& $php backend/bin/test-volunteer-api.php
```

Tes backend memakai record dan kontak `DATA UJI` lalu membersihkan record tersebut.
## Lokasi evakuasi

Skema lokasi evakuasi ditambahkan secara terpisah oleh `database/migrations/005_create_evacuation_locations.sql`. Migrasi hanya membuat tabel `evacuation_locations`; tidak menghapus atau mengubah data pos pemantauan, laporan, admin, maupun data yang sudah tersimpan di tabel lain. Tidak ada seed otomatis. Lokasi resmi dimasukkan melalui admin setelah migrasi.

### Daftar dan detail publik

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `GET /api/evacuation-locations.php` | Tidak | Daftar lokasi aktif, diurutkan menurut wilayah lalu nama. |
| `GET /api/evacuation-locations.php?type=evacuation_point` | Tidak | Filter titik evakuasi. Tipe lain yang tersedia: `post`. |
| `GET /api/evacuation-locations.php?type=evacuation_route` | Tidak | Mengembalikan daftar kosong sampai data rute resmi memiliki sumber dan API geometri tersendiri. Titik lokasi tidak dihubungkan menjadi garis rute. |
| `GET /api/evacuation-locations/detail.php?id=<evac-id>` | Tidak | Detail lokasi aktif berdasarkan ID yang sama dengan daftar dan marker. |

Contoh item daftar/detail:

```json
{
  "id": "evac-<random-hex>",
  "name": "Nama lokasi terverifikasi",
  "location_type": "evacuation_point",
  "address": null,
  "area": "Kabupaten/Kota",
  "subdistrict": null,
  "latitude": -0.9,
  "longitude": 100.4,
  "facilities": null,
  "capacity": null,
  "contact": null,
  "operating_hours": null,
  "operational_status": null,
  "source_name": null,
  "is_active": true,
  "updated_at": "2026-10-26T10:00:00+07:00"
}
```

`location_type` hanya `evacuation_point` atau `post`; pengukuran dan status operasional tidak diasumsikan. Nilai fasilitas, kapasitas, kontak, jam operasional, sumber, dan status dapat `null` bila belum dicatat. Aplikasi menampilkannya sebagai belum tersedia. Koordinat adalah lintang/bujur WGS84; navigasi meneruskan koordinat tujuan ke aplikasi peta dan tidak menyatakan rute aman dari banjir. Jarak yang dihitung aplikasi adalah jarak garis lurus dari lokasi asal perangkat atau titik asal manual, bukan jarak jalan.

### API admin (Bearer wajib)

| Metode dan URL | Fungsi |
| --- | --- |
| `GET /api/admin/evacuation-locations.php` | Daftar semua lokasi, termasuk yang dinonaktifkan, untuk pengelolaan admin. |
| `POST /api/admin/evacuation-locations.php` | Membuat lokasi baru; ID dibuat server. |
| `POST /api/admin/evacuation-locations/update.php` | Mengubah lokasi berdasar `id`, termasuk mengaktifkan/menonaktifkan; tidak menghapus lokasi. |

Payload create/update memakai JSON: `name` (wajib, 1â€“160 karakter), `location_type` (`evacuation_point` atau `post`), `area` (wajib, 1â€“160 karakter), `latitude` (-90..90), `longitude` (-180..180), serta field opsional `address` (maks. 255), `subdistrict` (160), `facilities` (maks. 30 teks, masing-masing 1â€“80 karakter), `capacity` (bilangan bulat nonnegatif), `contact` (100), `operating_hours` (160), `operational_status` (100), `source_name` (200), dan `is_active` (boolean). Field opsional kosong disimpan sebagai `NULL`; kapasitas dan fasilitas tidak diisi contoh oleh server. Update menambahkan `id` dari record yang dipilih. ID, waktu audit, dan admin pencatat ditentukan server.

Semua request admin memakai `Content-Type: application/json` dan `Authorization: Bearer <access_token>`. HTTP 401 berarti sesi tidak ada/kedaluwarsa; klien menghapus sesi lokal dan menampilkan alur login admin. HTTP 404 berarti lokasi detail tidak ada atau tidak aktif; HTTP 422 berisi kesalahan validasi per field. Tidak ada endpoint delete agar perubahan tidak menghilangkan riwayat identitas lokasi. Endpoint publik hanya mengembalikan lokasi aktif.

### Migrasi dan uji manual

Pastikan migrasi autentikasi admin sudah diterapkan, kemudian jalankan migrasi lokasi dari root proyek:

```powershell
$php = 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe'
& $php backend/bin/migrate-evacuation.php
```

Migrasi memeriksa tabel `admins` dan berhenti jika belum ada. Bila tabel lokasi telah ada, ia selesai tanpa menjalankan DDL lagi. Migrasi ini tidak mengisi lokasi otomatis. Setelah masuk sebagai admin, buka **Kelola Evakuasi**, masukkan lokasi yang sudah terverifikasi beserta koordinatnya, lalu simpan. Periksa GET publik, marker, kartu, detail, dan navigasi untuk memastikan memakai ID dan koordinat record yang sama. Uji filter **Semua**, **Titik Evakuasi**, **Jalur Evakuasi**, dan **Posko**; filter jalur menampilkan keadaan kosong sampai API rute tersedia. Uji izin lokasi diterima dan ditolak: label jarak hanya tampil saat titik asal tersedia. Sesi admin kedaluwarsa dapat diuji dengan logout atau mencabut sesi, kemudian mencoba muat ulang daftar admin.

Form admin memakai peta OSM yang sudah digunakan aplikasi. Pencarian nama/alamat mengirim satu permintaan hanya setelah admin menekan Cari atau Enter; tidak ada autocomplete. Proxy admin `POST /api/admin/evacuation-geocoding.php` memakai Nominatim tanpa API key, membatasi kueri ke Indonesia dan konteks Sumatera Barat, menyimpan cache hasil 30 hari di `backend/storage/geocoding-cache`, serta menyerialkan permintaan keluar agar jarak antarpermintaan sedikitnya satu detik untuk aplikasi ini. `EVACUATION_GEOCODER_BASE_URL` dapat mengganti host Nominatim-compatible di server tanpa perubahan Flutter; jangan memasukkan kunci rahasia ke Flutter. Reverse lookup baru dicoba setelah pin dipilih, dan alamat hasilnya menjadi saran yang harus dipilih admin. Nama lokasi tidak diisi dari hasil geocoder. Jika layanan gagal, peta/pin dan isian manual tetap tersedia.

Pencarian kosong mengembalikan HTTP 200 dengan `results: []`; ini berbeda dari kegagalan jaringan/provider (HTTP 502), rate limit provider (HTTP 429), dan sesi admin tidak valid (HTTP 401). Reverse lookup tanpa alamat mengembalikan HTTP 404. Kegagalan upstream dicatat di output error PHP sebagai kategori, status upstream, dan kode cURL tanpa mencatat kueri, koordinat, atau token. PHP dev server memakai `backend/php-dev.ini`, yang harus memuat ekstensi `curl`, `mbstring`, `openssl`, serta CA bundle Laragon untuk TLS.

Layanan publik Nominatim tidak memerlukan akun atau API key, tetapi [kebijakan resminya](https://operations.osmfoundation.org/policies/nominatim/) membatasi seluruh lalu lintas aplikasi maksimal satu request per detik, melarang autocomplete, meminta User-Agent/Referer yang mengidentifikasi aplikasi, atribusi OSM, dan cache. Parameter pencarian dan reverse mengikuti [dokumentasi Search](https://nominatim.org/release-docs/latest/api/Search/) dan [Reverse](https://nominatim.org/release-docs/latest/api/Reverse/). Hasil pencarian diberi atribusi pada formulir; tim deployment perlu memastikan persyaratan ODbL untuk data yang disimpan/dipublikasikan dipenuhi. Layanan Nominatim dapat mengganti kebijakan atau menolak penggunaan, sehingga volume yang melampaui penggunaan admin moderat memerlukan layanan geocoding yang dikelola sendiri atau penyedia lain.

Tes endpoint berbasis server dev memakai satu sesi admin sementara, memverifikasi auth dan koordinat, penyimpanan lokasi bertanda `DATA UJI` pada koordinat Padang, serta konsistensi detail/daftar setelah edit. Tes geocoding tidak memanggil internet: kueri invalid ditolak sebelum permintaan keluar. Skrip hanya membersihkan record unik yang dibuat oleh pemanggilan tes tersebut dan sesi token sementaranya:

```powershell
& $php backend/bin/test-evacuation-api.php
```

## Data pos pemantauan

Implementasi backend menambahkan tiga tabel melalui `database/migrations/004_create_monitoring_stations.sql`. Data identitas pos berada di `monitoring_stations`, sedangkan seri pengukuran disimpan terpisah di `water_level_measurements` dan `rainfall_measurements`. Tipe `awlr`, `arr`, `awlr_arr`, dan `cctv` menentukan pengukuran yang boleh dicatat; CCTV tidak mewajibkan pengukuran hidrologi. ID pos dibuat server dengan format stabil `station-<random-hex>` dan dipakai pada daftar, detail, serta pengukuran.

### Daftar dan detail publik

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `GET /api/stations.php` | Tidak | Daftar pos aktif, terbaru untuk nilai pengukuran; identitas diurutkan menurut wilayah lalu nama. |
| `GET /api/stations.php?station_type=awlr` | Tidak | Filter tipe persis: `awlr`, `arr`, `awlr_arr`, atau `cctv`. |
| `GET /api/stations/detail.php?id=<station-id>` | Tidak | Detail pos, pengukuran terbaru, dan riwayat grafik 24 jam. |

Contoh bentuk respons daftar:

```json
{
  "success": true,
  "stations": [{
    "id": "station-<random-hex>",
    "name": "Nama pos terverifikasi",
    "area": "Kabupaten/Kota",
    "street_name": null,
    "station_type": "awlr",
    "latitude": -0.9,
    "longitude": 100.4,
    "source_name": "Instansi sumber",
    "thresholds_cm": null,
    "status": null,
    "latest_water_level": {"value_cm": 123.45, "measured_at": "2026-10-26T10:00:00+07:00"},
    "latest_rainfall": null
  }]
}
```

`latest_water_level` hanya tersedia pada tipe AWLR/combined; `latest_rainfall` hanya pada ARR/combined. Detail menambahkan `water_level_history_24h` dan `rainfall_history_24h`, masing-masing maksimum 500 titik aktif dalam urutan waktu naik untuk grafik. Catatan latihan dikecualikan. Catatan lama dengan metadata tambahan `NULL` tetap dapat dibaca dan diberi `data_classification: "unclassified_legacy"`; catatan itu tidak dipakai menghitung status. Respons menyertakan waktu pengamatan, waktu pencatatan, sumber, klasifikasi, metadata acuan muka air/ambang, dan periode hujan bila tersedia. Semua waktu disimpan UTC dan dikembalikan ISO 8601 ber-offset WIB (`+07:00`). Status `null` berarti acuan, ambang, sumber, kesegaran, atau data operasional belum memenuhi syarat. Admin pencatat tidak dibuka pada endpoint publik.

### API admin (Bearer wajib)

| Metode dan URL | Fungsi |
| --- | --- |
| `POST /api/admin/stations.php` | Membuat pos, ID dihasilkan server. |
| `POST /api/admin/stations/update.php` | Mengubah identitas/koordinat/tipe/ambang/keaktifan berdasarkan `id`. Field ambang dan metadata acuan yang dihilangkan dipertahankan; kirim `null` untuk mengosongkannya. Tidak menghapus riwayat. |
| `POST /api/admin/water-level-measurements.php` | Mencatat tinggi muka air untuk AWLR atau combined. |
| `POST /api/admin/rainfall-measurements.php` | Mencatat curah hujan untuk ARR atau combined. |

Pada edit pos, tiga field ambang yang tidak dikirim berarti pertahankan konfigurasi tersimpan. Untuk mengubah ambang, kirim ketiga nilai bersama metadata sumber dan acuan yang diperlukan; validasi sumber resmi dan verifikasi acuan tetap berlaku. Untuk menghapus, kirim `null` secara eksplisit pada ketiga field ambang (dan `threshold_source_name`). Mematikan bagian ambang di UI hanya menyembunyikan pengaturan dan tidak menghapus konfigurasi.

Form **Kelola Pos** memakai pemilih peta OpenStreetMap dan proxy geocoding admin yang sama dengan formulir Titik Evakuasi (`POST /api/admin/evacuation-geocoding.php`). Pencarian hanya dikirim setelah admin menekan Cari atau Enter, dibatasi konteks Sumatera Barat, dan hasilnya harus dipilih sebelum koordinat pin berubah. Admin dapat memindahkan pin dengan mengetuk peta atau menggeser pin. Reverse geocoding hanya menyajikan saran untuk `street_name`; nama pos tetap harus dikonfirmasi admin dan hasil pencarian bukan bukti bahwa lokasi merupakan pos resmi. Cache 30 hari, jeda permintaan satu detik, atribusi, dan ketentuan Nominatim mengikuti uraian di bagian evakuasi di atas. Izin lokasi perangkat baru diminta ketika admin menekan **Gunakan lokasi saya**; mengganti pin yang sudah dipilih memerlukan konfirmasi. Latitude/longitude pada API pos sudah ada dan memakai validasi rentang; tidak ada migration tambahan untuk pemilih ini. Pemindahan titik tidak mengubah ID pos, metadata acuan/ambang, atau riwayat pengukuran.

Form **Kelola Pos** memakai pemilih peta OpenStreetMap dan proxy geocoding admin yang sama dengan formulir Titik Evakuasi (`POST /api/admin/evacuation-geocoding.php`). Pencarian hanya dikirim setelah admin menekan Cari atau Enter, dibatasi konteks Sumatera Barat, dan hasilnya harus dipilih sebelum koordinat pin berubah. Admin dapat memindahkan pin dengan mengetuk peta atau menggeser pin. Reverse geocoding hanya menyajikan saran untuk `street_name`; nama pos tetap harus dikonfirmasi admin dan hasil pencarian bukan bukti bahwa lokasi merupakan pos resmi. Cache 30 hari, jeda permintaan satu detik, atribusi, dan ketentuan Nominatim mengikuti uraian di bagian evakuasi di atas. Izin lokasi perangkat baru diminta ketika admin menekan **Gunakan lokasi saya**; mengganti pin yang sudah dipilih memerlukan konfirmasi. Latitude/longitude pada API pos sudah ada dan memakai validasi rentang; tidak ada migration tambahan untuk pemilih ini. Pemindahan titik tidak mengubah ID pos, metadata acuan/ambang, atau riwayat pengukuran.

Semua request memakai `Content-Type: application/json` dan header `Authorization: Bearer <access_token>` dari login admin yang telah ada. Tanpa bearer valid endpoint menolak dengan HTTP 401. Contoh membuat pos:

```json
{
  "name": "Nama pos terverifikasi",
  "area": "Kabupaten/Kota",
  "street_name": null,
  "station_type": "awlr",
  "latitude": -0.9,
  "longitude": 100.4,
  "source_name": "Instansi sumber",
  "threshold_waspada_cm": null,
  "threshold_siaga_cm": null,
  "threshold_bahaya_cm": null
}
```

Pencatatan tinggi muka air memerlukan `station_id`, `value_cm`, `measured_at`, `source_name`, dan boolean `is_training`. Pencatatan hujan memakai `value_mm` serta wajib menyertakan `period_start` dan `period_end`. Nilai disimpan dalam cm/mm, nonnegatif dengan maksimal dua angka desimal. Untuk koreksi, kirim `correction_of_id` dan `correction_reason`; catatan baru ditautkan ke catatan lama dan catatan lama dipertahankan. Duplikat aktif pada pos dan waktu/periode yang sama mengembalikan HTTP 409. Waktu harus ISO 8601 ber-offset atau waktu lokal yang ditafsirkan WIB; waktu masa depan ditolak HTTP 422. Server merekam admin pencatat dari bearer token.

Tipe pos menghalangi pencatatan sensor yang tidak sesuai. `awlr` menerima muka air, `arr` menerima hujan, `awlr_arr` menerima keduanya, dan `cctv` tidak menerima pengukuran muka air/hujan. HTTP 404 menandakan pos tidak ada/tidak aktif; HTTP 422 melaporkan kesalahan field; HTTP 401 menandakan sesi admin hilang/kedaluwarsa; HTTP 500 memakai pesan generik.

### Ambang status dan sumber data

BRD menyebut status Normal, Waspada, Siaga, dan Bahaya, tetapi tidak menetapkan angka ambang per pos. Karena itu ketiga kolom ambang cm opsional dan default-nya kosong; server mengirim `thresholds_cm: null` dan `status: null` sampai seluruh ambang tersedia. Jika dikonfigurasi, urutannya harus Waspada â‰¤ Siaga â‰¤ Bahaya dan status muka air dihitung dari nilai latest dengan pembanding `>=`. Angka ambang hanya boleh diisi dari acuan instansi yang berwenang, bukan dari data demonstrasi pada model Flutter. Kolom `source_name` mendokumentasikan sumber pos/konfigurasi yang dipakai.

Nilai demonstrasi Flutter saat ini (pos, lokasi, angka hujan, tinggi muka air, dan ambang) bukan data pemantauan resmi dan tidak dimigrasikan atau dimasukkan ke database. Tidak ada seed resmi maupun seed data contoh yang dijalankan. Tes integrasi membuat data dengan label `DATA UJI` secara sementara melalui API lalu menghapus record pos dan pengukurannya setelah tes.

BRD tidak menetapkan jendela akumulasi baku untuk curah hujan. API mewajibkan admin memasukkan awal dan akhir periode sesuai catatan sumber; sistem tidak menebak durasi atau memberi label intensitas/jumlah harian. API mengembalikan riwayat pengukuran, bukan agregasi harian.

### Menjalankan migrasi dan tes backend

Jalankan dari root proyek setelah memeriksa skema. CLI hidrologi membandingkan seluruh kolom yang diwajibkan pada ketiga tabel: bila semua ada, ia berhenti tanpa perubahan; bila skema parsial, ia berhenti agar dapat ditinjau. Migration 005 hanya menambah kolom/index/constraint nullable atau ber-default dan tidak mengisi metadata record lama:

```powershell
$php = 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe'
& $php backend/bin/migrate-hydrology-manual.php
```

Pastikan server dev di port 8000 aktif, lalu jalankan pemeriksaan API. Script memerlukan satu akun admin aktif untuk membuat sesi uji sementara, tidak meminta/mencetak kredensial, memakai nama/sumber `DATA UJI`, dan menghapus hanya ID pos/pengukuran serta sesi yang dibuat oleh putaran tes. Jika menemukan fixture lama, tes berhenti tanpa menghapusnya:

```powershell
& $php backend/bin/test-monitoring-api.php
```

## Autentikasi administrator

Autentikasi admin memakai bearer token acak yang disimpan hanya di memori klien. Server menyimpan hash SHA-256 token; token berlaku 12 jam dan dapat dibatalkan saat logout. Flutter Web dan Android memakai header yang sama sehingga tidak bergantung pada cookie lintas origin. Aplikasi umum tetap dapat digunakan tanpa login.

### Buat skema dan akun admin awal

Migrasi menambah `admins`, `admin_sessions`, dan `admin_login_attempts`; tidak mengubah tabel `reports`. Jalankan dari root proyek dengan PHP Laragon:

```powershell
$php = Get-ChildItem 'D:\laragon\bin\php' -Filter php.exe -Recurse | Select-Object -First 1 -ExpandProperty FullName
& $php backend/bin/migrate-admin-auth.php
```

Perintah memeriksa tiap tabel dan melewati tabel yang sudah ada tanpa menimpanya. Jika migrasi terhenti di tengah, periksa struktur tabel sebelum menjalankan kembali.

Buat akun secara lokal melalui CLI. Tidak ada pendaftaran admin publik dan password tidak diterima sebagai argumen command line:

```powershell
$php = Get-ChildItem 'D:\laragon\bin\php' -Filter php.exe -Recurse | Select-Object -First 1 -ExpandProperty FullName
$secure = Read-Host 'Password admin (minimal 12 karakter)' -AsSecureString
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
  $plain | & $php backend/bin/create-admin.php --email admin@example.com --name 'Administrator'
} finally {
  [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
  $plain = $null
}
```

CLI menyimpan `password_hash()` dan tidak menampilkan password. Password minimum 12 karakter.

### Rute

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `POST /api/admin/login.php` | Tidak | Login JSON `{ "email": "...", "password": "..." }`; sukses HTTP 200 mengembalikan `access_token`, `token_type: "Bearer"`, `expires_at`, serta identitas admin publik. |
| `GET /api/admin/me.php` | Bearer | Memeriksa sesi aktif dan mengembalikan identitas admin. Tanpa token, token salah, kedaluwarsa, nonaktif, atau dicabut: HTTP 401. |
| `POST /api/admin/logout.php` | Bearer | Mencabut sesi server; token yang sama sesudahnya ditolak HTTP 401 oleh `/me.php`. |

Semua respons memakai JSON generik dan tidak mengembalikan hash password, hash token, atau error internal. Header autentikasi dikirim sebagai `Authorization: Bearer <access_token>`. CORS menerima header `Authorization` untuk origin Flutter Web lokal. Percobaan login dibatasi maksimal lima kegagalan per 15 menit untuk bucket email dan alamat klien yang disimpan sebagai hash; respons pembatasan adalah HTTP 429. Token tidak dicatat ke log. Token Flutter hanya di memori; setelah aplikasi dimulai ulang admin harus login kembali.

Contoh request (gunakan password akun lokal Anda; jangan simpan token ke repositori):

```sh
curl -i -X POST http://127.0.0.1:8001/api/admin/login.php \
  -H 'Content-Type: application/json' \
  -d '{"email":"admin@example.com","password":"<password>"}'
curl -i http://127.0.0.1:8001/api/admin/me.php -H 'Authorization: Bearer <access_token>'
curl -i -X POST http://127.0.0.1:8001/api/admin/logout.php -H 'Authorization: Bearer <access_token>'
```

## Pengelolaan laporan admin

Migration audit menambah `processed_by_admin_id`, `processed_at` (UTC), dan `rejection_reason` nullable ke `reports`, serta foreign key ke akun admin. Data/status lama tidak ditimpa. Jalankan sekali dari root proyek; CLI memeriksa skema sebelum mengubahnya:

```powershell
$php = Get-ChildItem 'D:\laragon\bin\php' -Filter php.exe -Recurse | Select-Object -First 1 -ExpandProperty FullName
& $php backend/bin/migrate-report-review.php
```

| Metode dan URL | Auth | Fungsi |
| --- | --- | --- |
| `GET /api/admin/reports.php` | Bearer | Daftar semua laporan dari database, terbaru dahulu. Filter lokasi dan status diterapkan di aplikasi admin. Hanya mengirim field tampilan dan URL foto berdasarkan ID. |
| `POST /api/admin/reports/status.php` | Bearer wajib pada setiap request | Ubah laporan Menunggu menjadi `terverifikasi` atau `ditolak`. |

Request perubahan status:

```json
{"report_id":"report-<random-hex>","status":"terverifikasi"}
```

Untuk menolak, `rejection_reason` wajib berisi 5â€“500 karakter. Server hanya mengizinkan transisi dari `menunggu`, mengambil admin dari sesi bearer aktif, dan menetapkan waktu pemrosesan UTC. ID admin pemroses serta alasan penolakan disimpan pada laporan. Request tanpa sesi valid mendapat 401, laporan yang sudah diproses mendapat 409, dan payload tidak valid mendapat 422. Field audit dari klien ditolak. Endpoint daftar publik tidak mengirim alasan penolakan maupun metadata admin, tetapi tetap mengirim status terbaru setelah daftar dimuat ulang. Endpoint POST publik tetap memaksa status `menunggu` dan menolak field `status`.

Di UI, admin memilih laporan lalu menekan Verifikasi (dengan konfirmasi) atau Tolak (wajib alasan). Daftar dan detail dimuat ulang/diperbarui setelah perubahan sukses. API tidak menyediakan pengubahan ulang status yang sudah final.

## Daftar laporan publik

- **Metode:** `GET`
- **URL lokal:** `http://127.0.0.1:8001/api/reports.php`
- **Autentikasi:** belum diterapkan.

Mengembalikan laporan dari MySQL terbaru dahulu (`created_at DESC`, lalu ID). Filter status dan pencarian lokasi diterapkan pada data yang diterima aplikasi. Respons hanya berisi field tampilan; tidak menyertakan path/metadata file, konfigurasi, atau kolom pembaruan internal.

```json
{
  "success": true,
  "reports": [{
    "id": "report-<random-hex>",
    "location": "Kota Padang",
    "description": "Genangan terlihat di jalan.",
    "occurred_at": "2026-10-26T09:30:00+07:00",
    "flood_depth_cm": 12.5,
    "latitude": null,
    "longitude": null,
    "status": "menunggu",
    "reported_at": "2026-10-26T10:00:00+07:00",
    "photo_url": "/api/report-photo.php?id=report-<random-hex>"
  }]
}
```

Nilai `flood_depth_cm` dapat `null`; status adalah `menunggu`, `terverifikasi`, atau `ditolak`. `occurred_at` dan `reported_at` dikirim dalam ISO 8601 dengan offset WIB. `reported_at` berasal dari `created_at` UTC. UI detail membuka record yang sudah dipilih dari respons daftar; endpoint detail JSON terpisah belum tersedia.

### Foto laporan

- **Metode:** `GET http://127.0.0.1:8001/api/report-photo.php?id=<ID-laporan>`
- Endpoint hanya menerima ID laporan, kemudian mencari path tersimpan melalui query database terparameterisasi. Path file tidak diterima dari klien maupun dikirim dalam respons.
- Foto disajikan dari `backend/storage/reports`, di luar document root, setelah MIME dan konten gambar diperiksa kembali. Sukses mengembalikan byte gambar dengan MIME yang terdeteksi; ID/file yang tidak ditemukan mengembalikan respons JSON 404 generik.

## Kirim laporan

- **Metode:** `POST`
- **URL lokal:** `http://127.0.0.1:8001/api/reports.php`
- **Content-Type:** `multipart/form-data`
- **Autentikasi:** belum diterapkan pada tahap ini.

### Field form

| Field | Tipe | Aturan |
| --- | --- | --- |
| `location` | teks | Wajib, 3â€“255 karakter setelah trim. |
| `description` | teks | Wajib, minimal 10 karakter setelah trim. |
| `photo` | file | Wajib; isi harus JPEG, PNG, GIF, atau WebP valid; maksimal 10 MiB. Ekstensi nama file tidak dipercaya. |
| `occurred_at` | teks | Wajib; ISO 8601 (`YYYY-MM-DDTHH:mm:ss+07:00`) atau waktu lokal tanpa offset yang ditafsirkan sebagai WIB (`Asia/Jakarta`). Tidak boleh di masa depan. |
| `flood_depth_cm` | teks/angka | Opsional; kosong berarti `NULL`. Jika diisi, harus positif; presisi mengikuti kolom `DECIMAL(20,6)`. Koma desimal diterima. |
| `latitude`, `longitude` | angka desimal | Opsional bersama-sama. Jika dikirim, keduanya wajib angka finite dalam rentang latitude `-90..90` dan longitude `-180..180`. Kiriman alamat manual tanpa koordinat tetap diterima. |

Status tidak diterima dari klien; status selalu diset server ke `menunggu`. Mengirim field `status` akan menghasilkan kesalahan validasi.

Koordinat disimpan sebagai titik yang ditandai pelapor, bukan bukti maupun verifikasi kejadian. Jalankan `php backend/bin/migrate-report-coordinates.php` untuk menerapkan `database/migrations/012_add_report_coordinates.sql`; migrasi menambah dua kolom nullable dan batas pasangan/rentang, laporan lama tetap bernilai `NULL`, dan skrip aman dijalankan ulang. API daftar menyertakan `latitude` dan `longitude` sebagai angka atau `null`; API publik hanya mengirim koordinat ketika status `terverifikasi`, sedangkan admin melihat titik untuk semua status. Detail publik hanya menampilkan peta untuk laporan terverifikasi. Tidak ada koordinat yang dibuat untuk laporan lama.

### Respons sukses â€” HTTP 201

```json
{
  "success": true,
  "report": {
    "id": "report-<random-hex>",
    "status": "menunggu"
  }
}
```

Backend selalu mengembalikan HTTP 201 untuk pembuatan laporan. Klien juga menerima HTTP 200 hanya sebagai kompatibilitas bila JSON memuat `success: true` dan tanda terima dengan ID server berpola `report-` + 32 digit heksadesimal serta status awal `menunggu`. Halaman HTML, respons kosong, ID lain, atau status lain tidak dianggap sukses; untuk respons 200 tanpa tanda terima, form meminta pengguna memeriksa daftar/admin sebelum mencoba lagi agar tidak membuat duplikat.

### Respons validasi â€” HTTP 422

```json
{
  "success": false,
  "message": "Validasi laporan gagal.",
  "errors": {
    "photo": "Foto kondisi genangan wajib dilampirkan."
  }
}
```

HTTP 413 menunjukkan ukuran permintaan melewati batas total PHP; HTTP 415 berarti content type bukan multipart; HTTP 500 menggunakan pesan umum tanpa detail internal.

## Waktu

Waktu kejadian disimpan di MySQL dalam UTC (`DATETIME`). Waktu lokal tanpa offset ditafsirkan sebagai WIB, lalu dikonversi ke UTC. Nilai ber-offset (misalnya `+07:00`) dikonversi berdasarkan offset tersebut. Timestamp database dikembalikan ke WIB saat ditampilkan oleh aplikasi. Zona sesi koneksi backend ditetapkan ke UTC.

## Unggahan foto

PHP dev server memakai [php-dev.ini](../backend/php-dev.ini): batas file 10 MiB dan batas total multipart 12 MiB untuk memberi ruang bagi field dan multipart overhead. Foto dicek dari MIME dan konten gambar, diberi nama acak, lalu disimpan ke `backend/storage/reports/`, di luar document root `backend/public`. Path relatif dan metadata file disimpan dengan PDO prepared statement. Bila transaksi database gagal, file yang baru dipindahkan dihapus.

## Menjalankan Flutter dengan API lokal

Frontend membaca base URL dari `REPORTS_API_BASE_URL`; nilai default-nya `http://127.0.0.1:8001`, sama dengan backend lokal yang dijalankan memakai `backend/php-dev.ini`. Untuk Flutter web, jalankan dari `frontend` dengan port dan hostname tetap agar origin diizinkan CORS:

```powershell
cd C:\Projects\Banjir_Sumbar\frontend
flutter run -d chrome --web-hostname 127.0.0.1 --web-port 5000 --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Backend mengizinkan origin dev web `http://127.0.0.1:5000` dan `http://localhost:5000`, serta menangani preflight `OPTIONS`. Saat dijalankan dengan PHP development server (`php -S`), origin HTTP loopback `localhost`, `127.0.0.1`, dan `[::1]` di port dev mana pun juga diizinkan. Ini mencakup port alternatif yang dipilih Flutter bila port tetap sedang terpakai; origin HTTPS atau host lain tetap ditolak.

Klien Flutter membaca base URL compile-time dari `REPORTS_API_BASE_URL` (default `http://127.0.0.1:8001`) dan membentuk URL `POST /api/reports.php`. Dalam build debug, log `banjir_sumbar.report_api` menampilkan origin/endpoint dan status HTTP atau jenis kegagalan transport di DevTools Console. Log tidak memuat isian, foto, atau konfigurasi kredensial. Untuk HTTP 4xx/5xx, pesan JSON server ditampilkan; kegagalan transport browser dilaporkan terpisah karena dapat berasal dari jaringan atau CORS.

Setelah mengubah `REPORTS_API_BASE_URL`, hentikan Flutter lalu jalankan ulang dengan `--dart-define`; hot reload tidak mengganti nilai compile-time tersebut. Jika gagal, periksa log `banjir_sumbar.report_api` dan tab Network browser: respons HTTP berarti server sudah dijangkau dan pesannya ditampilkan di form; kegagalan transport tanpa respons dapat menunjukkan CORS atau server tidak terjangkau.

Untuk Android fisik melalui USB, pastikan server PHP berjalan di laptop port 8000 dan USB debugging aktif. Instalasi Android SDK laptop ini berada di `C:\Users\user\AppData\Local\Android\Sdk`; jalankan:

```powershell
cd C:\Projects\Banjir_Sumbar\frontend
& 'C:\Users\user\AppData\Local\Android\Sdk\platform-tools\adb.exe' devices
& 'C:\Users\user\AppData\Local\Android\Sdk\platform-tools\adb.exe' reverse tcp:8000 tcp:8000
flutter devices
flutter run -d <device-id> --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001
```

Ganti `<device-id>` dengan ID perangkat dari `flutter devices`. Atribut cleartext HTTP lokal hanya ditambahkan pada manifest build debug Android; build release tidak diberi izin tersebut. `127.0.0.1` pada aplikasi Android diteruskan ke laptop oleh `adb reverse`.

Setelah POST sukses (HTTP 201), UI memuat ulang endpoint daftar dan menampilkan laporan yang baru jika pemuatan berhasil. Jika GET gagal, layar mempertahankan state gagal dan tombol coba lagi tanpa mengganti data dari server dengan data contoh. Status tetap ditentukan server sebagai `menunggu`.

## Contoh uji manual

File `sample.png` harus berupa gambar PNG valid:

```sh
curl -i -X POST http://127.0.0.1:8001/api/reports.php \
  -F "location=DATA UJI API - Kota Padang" \
  -F "description=DATA UJI: menguji endpoint laporan masyarakat." \
  -F "occurred_at=2020-01-01T10:30:00+07:00" \
  -F "flood_depth_cm=12,5" \
  -F "photo=@sample.png;type=image/png"
```

Kasus validasi yang perlu dicoba: kirim form tanpa field/file untuk respons HTTP 422; kirim file teks dengan nama berekstensi `.png` untuk memastikan konten selain gambar ditolak. Untuk validasi waktu depan, gunakan waktu WIB setelah saat pengujian.
