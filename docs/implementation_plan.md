# Rencana Implementasi

## Dasar, cakupan, dan cara membaca status

Dokumen ini mencerminkan pemeriksaan BRD Sistem Peringatan Dini Banjir Sumatera Barat versi 2.1 (2026), implementasi Flutter/PHP/MySQL, kontrak API, migrations, tes yang sudah tersedia, dan metadata runtime yang dibaca pada 2026-10-29. Perubahan dokumen ini tidak mengubah kebutuhan BRD atau menyatakan kesiapan operasional.

Target proyek adalah Android dan Web. Pengujian HP/Android tetap ditunda. Keputusan arsitektur proyek memakai Flutter, PHP native, dan MySQL/Laragon; BRD menyebut Firebase sebagai pilihan teknologi. Ini adalah keputusan implementasi proyek, bukan perubahan BRD.

Audit dokumentasi dan checklist operasional 2026-10-29 bersifat baca-saja: tidak ada kode/skema/data yang diubah dan tidak ada tes yang menulis data dijalankan. Bukti tes yang dirujuk berasal dari hasil tes terdahulu atau file tes di repository. Tes yang ada tidak otomatis membuktikan sumber data resmi, cakupan, atau kesiapan operasi.

- **Dibuat dan teruji**: fungsi tersedia dan ada hasil tes yang relevan. Ruang lingkup tes disebutkan; ini tidak membuktikan data operasional.
- **Dibuat; tes tersedia tetapi belum diverifikasi pada alur terkait**: kode atau tes ditemukan, tetapi hasil tes khusus/integrasi UI tidak tersedia.
- **Sebagian**: kebutuhan BRD belum sepenuhnya tercakup.
- **Belum dibuat**: tidak ditemukan pada alur aktif.
- **Perlu verifikasi data operasional**: record/metadata ada, tetapi sumber, akurasi, cakupan, atau kemutakhirannya belum dibuktikan.
- **Fase lanjutan**: BRD atau keputusan proyek menempatkannya di fase berikutnya; ini bukan gap yang perlu dikerjakan pada fase awal.

## Kondisi implementasi saat ini

| Fitur dan acuan BRD | Pengguna, admin, API, dan penyimpanan | Status, bukti, dan batas |
| --- | --- | --- |
| Onboarding dan logo — FR-01/02 | Onboarding Flutter memuat halaman pengenalan dan tombol mulai/lewati. Setelah onboarding, transisi logo lokal singkat menuju Beranda; transisi dilewati bila sistem mengurangi animasi. Tidak memakai API/DB. | **Dibuat dan diuji otomatis.** Tes startup mencakup alur transisi dan pengurangan animasi. Pemeriksaan manual Chrome belum dilakukan; pengujian HP/Android tetap ditunda. |
| Beranda — FR-03 | Layar aktif menggabungkan cuaca/prakiraan, status pos, evakuasi, berita, peringatan, dan kontak dari layanan terkait. Sapaan umum mengikuti waktu WIB tanpa login atau identitas personal. Tes widget beranda tersedia dan skenario utama pernah lulus. Tidak ada tabel Beranda tersendiri. | **Dibuat dan diuji otomatis.** Sapaan diuji pada rentang waktu WIB. Cuaca yang ditampilkan berbasis prakiraan BMKG; itu tidak sama dengan pengamatan cuaca saat ini. Isi juga bergantung pada data pos, lokasi evakuasi, dan berita. Pemeriksaan manual Chrome belum dilakukan. |
| Status Siaga — FR-03/05 | Pengguna membaca daftar/detail pos dan status dari API stasiun. Admin mengelola pos, ambang, dan catatan pengukuran. Tabel monitoring_stations dan water_level_measurements dibuat migration 004; metadata sumber manual ditambahkan migration 005. Tes API/widget status tersedia; skenario status pernah diuji. | **Sebagian; perlu verifikasi operasional.** Pembacaan muka air dicatat admin. Sumber, ambang, waktu kedaluwarsa, dan cakupan belum dibuktikan terhadap pemilik data. Integrasi hidrologi otomatis tetap mengikuti fase yang telah disepakati. |
| Peta Stasiun | Peta Flutter menampilkan pos dari API stasiun di atas OpenStreetMap; admin mengelola metadata lokasi. | **Dibuat; tes API tersedia, alur UI peta belum dibuktikan menyeluruh.** Metadata tiga pos ada; keberadaan koordinat atau label sumber di DB tidak membuktikan lokasinya resmi/akurat. CCTV live adalah fase lanjutan BRD. |
| Curah Hujan — FR-04/06 | Pengguna melihat nilai dan riwayat ARR dari API; admin memasukkan pengukuran. Tabel rainfall_measurements berasal dari migration 004/005. Tes layar dan klien tersedia. | **Sebagian; perlu verifikasi operasional.** Metadata runtime memuat satu pengukuran; sumber dan periode pengamatan belum lengkap/terverifikasi. Jangan menyebutnya feed sensor atau intensitas operasional tanpa bukti. |
| Detail Pos | Detail Flutter membaca data pos, pengukuran, dan area terdampak melalui endpoint stasiun. Admin mengelola catatan area terdampak; migration 013 membuat station_affected_areas. Tes klien daftar/detail tersedia. | **Dibuat; alur UI detail belum dibuktikan menyeluruh.** Tabel area terdampak kosong pada snapshot runtime; tampilan kosong bukan bukti bahwa tidak ada wilayah terdampak di lapangan. |
| Prakiraan Cuaca — FR-03/04 | API PHP mengambil prakiraan dari BMKG dan daftar lokasi Sumbar; Flutter memilih lokasi serta slot waktu. Tes klien/lokasi dan backend tersedia. Tidak memerlukan tabel aplikasi. | **Dibuat; sebagian.** Prakiraan bukan observasi saat ini. Ketersediaan BMKG/cache dan lokasi yang dilayani memengaruhi hasil. |
| Titik/Detail Evakuasi — FR-05/07/08 | Pengguna melihat daftar, peta, detail, dan arah ke tujuan; admin mengelola lokasi melalui API. Tabel evacuation_locations berasal dari migration 005. Tes API/widget tersedia. | **Sebagian; perlu verifikasi operasional.** Dua record ada pada snapshot. Jarak garis lurus dan pembukaan Google Maps tidak memverifikasi kelayakan titik atau rute aman banjir. Sumber, koordinat, kapasitas, kontak, dan status operasi harus diperiksa oleh pemilik lokasi. |
| Laporan — FR-06/10/11 | Pengguna mengirim lokasi, deskripsi, waktu dan foto; API menyimpan laporan berstatus awal. Admin memeriksa dan mengubah status. Migration 001–003 menyediakan penyimpanan dan riwayat review. Tes form/klien/API/admin tersedia; beberapa alur laporan pernah lulus tes. | **Dibuat dan teruji untuk alur yang diuji.** Record runtime ada, tetapi isi/sumbernya tidak diperiksa. Aturan akses dan publikasi laporan/foto tetap perlu dipastikan sebelum operasi. |
| Berita — FR-09 | Admin membuat dan menerbitkan artikel; API publik menyajikan artikel terbit dan sumber. Tabel news_articles dari migration 006/007. Tes API/klien/admin tersedia. | **Dibuat dan teruji menurut bukti repository.** Konten merupakan input editorial admin; kemutakhiran dan kebenaran tidak otomatis dijamin. |
| Donasi — FR-07/12 | Admin mengelola kampanye/rekening; pengguna mengirim konfirmasi transfer bank dan bukti; admin memverifikasi/menolak. Tabel kampanye, konfirmasi, bukti, dan riwayat ada pada migration 011. Tes klien/API tersedia. | **Sebagian.** Alur transfer manual tersedia, bukan pemrosesan pembayaran otomatis. Payment gateway/e-wallet tetap fase lanjutan sesuai BRD. Data kampanye dan rekening harus dipelihara admin. |
| Forum — BRD §9.5 | Tidak ditemukan layar aktif, endpoint, model, atau tabel forum pada source/migrations. | **Belum dibuat; fase lanjutan BRD.** Forum, koordinasi relawan, pelacakan bantuan, dan distribusi donasi berada di bagian Pengembangan Masa Depan, bukan FR versi awal. Tidak ada interaksi forum yang disimpan maupun tampilan forum aktif. |
| Volunteer — FR-08/13 | Program dikelola admin; pendaftaran publik menyimpan data dengan PII terenkripsi AES-256-GCM. Field tempat/tanggal lahir dan media sosial tersedia. Empat jenis dokumen diterima, dienkripsi, bernama acak, dan disimpan di luar document root. Daftar/detail/status/dokumen memerlukan Bearer admin dan permission khusus volunteer.manage; grant per admin diberikan melalui CLI resmi. Migration 008–009, tabel riwayat 015, dan field/tabel identitas/dokumen 016. Tes API sintetis dan klien tersedia; tes API terakhir mencakup submit, DB, detail, berkas, akses, dan status. | **Fitur inti dibuat dan diuji; kebijakan dokumen belum final.** Seluruh dokumen opsional sementara karena BRD belum menjelaskan kewajiban, konflik “KTP atau kartu” vs “KTP serta kartu”, batas usia/izin wali, retensi, dan penghapusan. Snapshot runtime: satu program, tiga pendaftaran, nol dokumen; jumlah bukan verifikasi kelayakan/sumber. Rincian kebijakan ada di volunteer_identity_documents.md. |
| Kegiatan Sosial — FR-14 | Admin menyimpan/menerbitkan kegiatan melalui API; pengguna membaca kegiatan. Tabel activities dari migration 010. Tes klien/API/widget tersedia. | **Dibuat dan teruji untuk alur yang diuji.** Data dan kemutakhiran tetap bergantung pada entri admin. |
| Peringatan — FR-09/15 | Admin menerbitkan pengumuman manual; pengguna membaca daftar/detail in-app. Tabel alert_announcements dari migration 014. Tes API/klien/widget tersedia. Preferensi terkait disimpan lokal. | **Sebagian.** Belum ada pemicu otomatis dari hidrologi/cuaca/lokasi, push token, FCM, atau notifikasi lokal. Pengumuman memerlukan pengelola dan sumber yang jelas. |
| Pengaturan — FR-11/17 | Preferensi lokasi, wilayah, pos, tema, dan switch peringatan disimpan pada perangkat. Halaman memuat kontak, bantuan/saran, dan informasi aplikasi; tes preferensi tersedia. | **Sebagian.** Switch peringatan belum mengaktifkan pengiriman. Bahasa saat ini hanya Indonesia. Aplikasi tidak memerlukan akun pengguna; preferensi tidak bergantung pada login. |
| Kontak penting — FR-10/16 | Kontak lokal dapat dibuka atau disalin; tes tersedia. Tidak ada API/DB khusus. | **Dibuat dan teruji menurut bukti repository.** Nomor dan sumber tetap harus diperiksa berkala oleh pemilik konten. |

Bukti sebelumnya mencakup 41 tes Flutter terpilih serta 26 pemeriksaan API Volunteer sintetis. Pembaruan 2026-10-29: 27 tes Flutter untuk sapaan WIB, transisi startup, pengurangan animasi, onboarding, dan navigasi Beranda lulus; `flutter analyze` bersih; `flutter build web --dart-define=REPORTS_API_BASE_URL=http://127.0.0.1:8001` berhasil. Build bukan pemeriksaan manual di Chrome. Pengujian HP/Android tetap ditunda.

## Pekerjaan tersisa menurut kategori

### 1. Kekurangan implementasi kebutuhan BRD versi awal

- Peringatan saat ini merupakan pengumuman manual dalam aplikasi; pengiriman berdasarkan perubahan kondisi/lokasi dan notifikasi ke perangkat belum tersedia.
- Rute evakuasi aman di dalam aplikasi belum ada. Fungsi yang ada mengurutkan jarak garis lurus dan membuka navigasi eksternal; kriteria “rute” perlu dicocokkan dengan pemilik BRD sebelum mengembangkan geometri rute.
- Observasi cuaca saat ini belum dibuktikan; layanan yang tersedia adalah prakiraan BMKG.
- Alur UI CRUD admin pada beberapa modul belum mempunyai cakupan widget/end-to-end yang merata.

### 2. Kebijakan yang belum ditentukan

- Volunteer: kewajiban KTP vs kartu pelajar/mahasiswa; kewajiban surat izin wali dan surat sehat; usia/kondisi wali; persetujuan, retensi, penghapusan; dan peran admin yang boleh membaca dokumen.
- Peringatan: pemicu, sumber yang mengesahkan, cakupan wilayah/lokasi, kanal, izin pengguna, serta kebijakan waktu pengiriman.
- Pos/pengukuran: interval pengamatan, satuan/periode hujan, aturan kedaluwarsa data, sumber ambang, dan prosedur koreksi/manual fallback.
- Evakuasi: apakah navigasi Google Maps memenuhi keluaran FR awal atau diperlukan rute tervalidasi petugas; siapa pemilik data dan siapa mengesahkan kelayakan.
- Cuaca: apakah slot prakiraan yang ditampilkan memenuhi kebutuhan “cuaca saat ini” pada BRD atau observasi terpisah diperlukan.
- Penomoran kebutuhan fungsional pada BRD perlu dirapikan oleh pemilik dokumen karena ada nomor FR yang berulang/berbeda antarbagian.

### 3. Data operasional yang belum terverifikasi

- Sumber, koordinat, nama/wilayah, jenis, ambang, dan pembaruan setiap pos.
- Asal, metode, satuan, waktu, interval/periode, status training, serta validitas pengukuran muka air/hujan.
- Sumber resmi, koordinat, alamat, kapasitas, kontak, jam operasi, dan status kelayakan tiap titik evakuasi.
- Cakupan kabupaten/kota dan kecukupan record aktif untuk wilayah yang akan dilayani.
- Keaslian/kemutakhiran konten berita, kampanye dan rekening, program Volunteer, kegiatan, peringatan, serta kontak.
- Daftar record, metadata yang tersedia, sumber acuan, tanggal pemeriksaan, dan hasilnya ada di operational-data-checklist.md. Seluruh hasil sumber saat ini ditandai “Belum terverifikasi”; metadata atau label sumber saja bukan bukti resmi.

### 4. Pengujian yang belum dilakukan

- Tes widget/end-to-end admin untuk login, create/update, validasi, izin, sesi kedaluwarsa, kegagalan jaringan, refresh, dan pembacaan ulang pada modul pos, evakuasi, donasi, Volunteer, serta kegiatan.
- Pemeriksaan manual Chrome untuk sapaan dan transisi logo; juga pemeriksaan responsive Web lintas viewport, aksesibilitas/keterbacaan, dan skenario offline/stale secara menyeluruh.
- Verifikasi operasional lapangan atas sumber data dan koordinat; tes otomatis tidak dapat menggantikannya.
- Pengujian HP/Android tetap ditunda. Tidak ada klaim hasil perangkat HP pada dokumen ini.

### 5. Fase lanjutan sesuai BRD/keputusan proyek

- CCTV live, setelah izin/sumber stream dan pemilik operasional disepakati.
- Payment gateway/e-wallet; konfirmasi transfer manual tetap tahap awal.
- Integrasi hidrologi otomatis sesuai fase yang telah disepakati, sumber resmi, kontrak data, akses, satuan, cakupan, dan validasi. Tidak dikerjakan dalam audit ini.
- Forum masyarakat, koordinasi relawan, pelacakan bantuan, dan distribusi donasi (BRD §9.5); tidak ditambahkan pada fase awal.
- Integrasi pemerintah lebih luas, chatbot, prediksi AI, serta iOS mengikuti keputusan/fase BRD dan proyek; tidak diperluas pada audit ini.

## Catatan desain kebutuhan kecil

BRD meminta sapaan Beranda tanpa mewajibkan akun pengguna. Beranda kini menampilkan sapaan umum berdasarkan jam WIB, tanpa nama/profil personal. Sesuai FR-02, tombol Lewati/Mulai menyelesaikan onboarding lalu menampilkan transisi logo dan nama aplikasi selama sekitar 620 ms sebelum Beranda. Transisi berjalan lokal, tidak menunggu API, dan dilewati saat sistem meminta pengurangan animasi. Tes otomatis lulus; pemeriksaan manual Chrome dan pengujian HP/Android belum dilakukan.

## Urutan penyelesaian yang disarankan

1. Verifikasi data operasional pos, pengukuran, dan evakuasi bersama pemilik/sumber yang berwenang menggunakan operational-data-checklist.md; jangan mengubah nilai sebelum ada bukti dan persetujuan.
2. Minta keputusan pemilik BRD untuk kebijakan dokumen Volunteer, makna cuaca saat ini, pemicu peringatan, dan cakupan rute evakuasi.
3. Perbarui implementasi hanya untuk kekurangan versi awal yang telah dikonfirmasi, tanpa mengambil pekerjaan fase lanjutan.
4. Tambahkan/selesaikan tes admin end-to-end dan pemeriksaan Web yang belum dilakukan; HP tetap ditunda.

## Batas klaim

Keberadaan layar, endpoint, skema, record, atau tes tidak membuktikan data resmi, cakupan seluruh Sumatera Barat, kelayakan lokasi, kesiapan petugas, akurasi ambang, atau kesiapan sistem untuk keputusan darurat. Tampilkan sumber dan waktu hanya bila dapat ditelusuri; jangan melabeli data manual sebagai otomatis/live.
