# Kontrak Data Hidrologi

**Status:** kontrak untuk pencatatan manual. Metadata dan workflow minimum telah diterapkan melalui migration 005 dan API/admin UI. Ketentuan yang masih menunggu keputusan ditandai secara eksplisit; angka ambang, datum, dan periode baku yang belum disahkan tidak boleh dianggap sebagai fakta operasional.

## 1. Cakupan dan sumber kebenaran

BRD Sistem Peringatan Dini Banjir Sumatera Barat v2.1 meminta pemantauan tinggi muka air dan curah hujan serta informasi status, sumber, dan pembaruan data. BRD tidak menetapkan datum pengukuran, nilai ambang resmi per pos, atau interval baku curah hujan. Implementasi yang diperiksa mencatat pengukuran secara manual oleh admin; belum ada ingest hidrologi otomatis. BMKG yang telah terintegrasi pada aplikasi menyediakan **prakiraan cuaca**, yang bukan pengukuran hidrologi pos dan tidak boleh dipakai sebagai pengganti tinggi muka air atau hujan terukur.

Kontrak ini menggunakan istilah:

- **Pos**: lokasi pengamatan yang memiliki identitas server tetap, nama, wilayah, jenis alat/parameter, dan sumber pengelolaan.
- **Pengukuran**: satu observasi untuk satu pos, parameter, waktu/periode, dan nilai.
- **Waktu pengamatan**: saat atau periode yang dirujuk nilai.
- **Waktu pencatatan**: saat server menerima entri admin.
- **Data operasional**: catatan yang telah dinyatakan layak untuk pemantauan nyata; bukan data latihan.

## 2. Identitas dan jenis pos

Setiap catatan harus merujuk `station_id` server yang tetap; nama pos saja tidak cukup sebagai identitas karena nama dapat sama. Nama, kabupaten/kota, wilayah/alamat, koordinat, status aktif, jenis pos, dan sumber pengelolaan harus konsisten dengan master pos. API saat ini mendukung jenis `awlr`, `arr`, `awlr_arr`, dan `cctv`; `awlr_arr` adalah pos gabungan yang dapat menerima kedua jenis pengukuran. CCTV bukan jenis pengukuran hidrologi.

| Jenis | Makna kontrak | Parameter yang dapat dicatat |
|---|---|---|
| AWLR | Pos duga air/tinggi muka air | Tinggi muka air |
| ARR | Pos penakar hujan | Curah hujan |
| Gabungan (`awlr_arr`) | Satu pos dengan alat/seri AWLR dan ARR | Tinggi muka air dan curah hujan, masing-masing sebagai catatan terpisah |

API menolak pencatatan parameter yang tidak sesuai jenis pos. Bila suatu perangkat atau seri pengamatan perlu identitas berbeda pada pos gabungan, implementasi sekarang tidak memiliki identitas alat/seri yang terpisah; kontrak minimum saat ini tetap mensyaratkan `station_id` dan jenis parameter.

## 3. Tinggi muka air dan datum

- Nilai tinggi muka air adalah angka desimal nonnegatif dalam **cm** (`level_cm`). Angka tidak boleh disimpan sebagai string berformat lokal atau dikonversi menjadi meter saat penyimpanan.
- Nilai hanya bermakna bila titik acuan vertikalnya diketahui. Setiap pos AWLR operasional harus menyatakan titik nol/patok/referensi yang dipakai dan bagaimana pembacaan alat dihubungkan ke referensi tersebut, termasuk dokumen atau sumber yang mengesahkannya.
- Kontrak **tidak menetapkan** apakah referensinya nol papan duga, nol sensor, benchmark, atau datum vertikal nasional. Hal itu harus ditentukan oleh pengelola data untuk setiap pos berdasarkan dokumentasi survei/alat yang sah.
- Ambang Waspada, Siaga, dan Bahaya harus dalam cm dan memakai referensi vertikal yang sama dengan pengukuran pos tersebut. Jika referensi berubah, ambang harus ditinjau dan ditautkan ke versi referensi yang benar sebelum status dihitung.
- Jangan menetapkan angka ambang tanpa sumber yang dapat ditelusuri (dokumen/otoritas, berlaku sejak, pos yang dicakup, dan referensi elevasi). Jika ambang tidak lengkap atau tidak bersumber, status adalah **Tidak diketahui**, bukan Normal.

## 4. Curah hujan dan periode akumulasi

- Nilai hujan adalah akumulasi dalam **mm** (`rainfall_mm`) untuk interval yang diketahui.
- Setiap pengukuran harus menyimpan `period_start` dan `period_end`, keduanya dengan zona waktu/offset yang eksplisit. Definisi interval disarankan `[period_start, period_end)` agar batas antarperiode tidak tumpang tindih.
- Nilai tanpa periode tidak boleh dilabeli mm/jam, hujan harian, atau akumulasi lain. Untuk data manual, admin harus memasukkan awal dan akhir periode sesuai catatan alat/sumber. Durasi periode tidak boleh ditebak oleh sistem.
- `measured_at` yang sekarang tersedia bukan pengganti yang cukup untuk dua batas periode hujan. Jika sistem sumber melaporkan waktu pembacaan akhir, simpan itu sebagai waktu pengamatan sumber selain periode akumulasi.

## 5. Waktu, zona waktu, dan pencatat

- Semua waktu harus mewakili instant yang tidak ambigu. Zona waktu antarmuka untuk Sumatera Barat adalah `Asia/Jakarta` (WIB, UTC+07:00); API menerima waktu ber-offset atau waktu lokal yang ditafsirkan sebagai WIB, menyimpan `DATETIME` dalam UTC, dan mengembalikan waktu dengan offset WIB.
- Untuk tinggi muka air, `measured_at` berarti waktu observasi sesaat yang ditampilkan sumber/petugas.
- Untuk hujan, `period_start`/`period_end` berarti rentang akumulasi; `measured_at` bila dipertahankan berarti waktu observasi/pelaporan sumber, bukan rentang akumulasi.
- `created_at` adalah waktu server mencatat entri. `recorded_by_admin_id` adalah admin terautentikasi yang mengirim entri dan harus diambil dari token server, bukan dipercaya dari payload klien.
- UI/API sebaiknya menampilkan waktu pengamatan atau periode dan waktu pencatatan secara terpisah. Data pengamatan lama yang baru dimasukkan tetap mempertahankan waktu pengamatan aslinya; sistem tidak boleh menyamakan keduanya.
- Waktu masa depan ditolak. Kebijakan tentang selisih maksimum antara waktu pengamatan dengan waktu pencatatan belum ditentukan.

## 6. Status dan ambang

Status hanya dihitung dari pengukuran tinggi muka air valid terbaru untuk pos aktif, dengan datum yang cocok, ambang lengkap dan bersumber, serta umur data yang masih memenuhi kebijakan kesegaran pos. Urutan nilai yang didukung API adalah `waspada <= siaga <= bahaya`.

| Kondisi nilai terhadap ambang | Status |
|---|---|
| `level_cm < waspada` | Normal |
| `waspada <= level_cm < siaga` | Waspada |
| `siaga <= level_cm < bahaya` | Siaga |
| `level_cm >= bahaya` | Bahaya |

Angka ambang tidak didefinisikan oleh dokumen ini. Bila ambang kosong/tidak bersumber, datum tidak diketahui/tidak cocok, tidak ada pengukuran, atau pengukuran kedaluwarsa menurut kebijakan yang disetujui, API dan UI harus menyatakan status tidak diketahui/kedaluwarsa, bukan Normal. Aturan status hujan tidak ditetapkan di skema/API sekarang dan tidak boleh diinferensikan dari ambang tinggi muka air.

## 7. Kosong, kedaluwarsa, duplikat, dan koreksi

- **Kosong:** tidak ada pengukuran berarti tidak diketahui. Nilai nol hanya boleh dicatat jika benar-benar diamati sebagai nol. Jangan mengisi nol otomatis atau meneruskan nilai terakhir seolah-olah baru.
- **Kedaluwarsa:** tentukan batas umur data per pos/jenis sumber bersama pengelola sebelum memakai status untuk keputusan operasional. Saat ini tidak ada konfigurasi/policy kesegaran; sampai disepakati, konsumen harus menampilkan waktu observasi dan tidak menyebut data lama sebagai kondisi terkini. Tidak ditetapkan angka batas umur di dokumen ini.
- **Duplikat:** kunci otomatis tabel sekarang tidak mencegah entri berulang untuk pos dan waktu yang sama. Untuk pencatatan manual, UI minimum harus memeriksa/memperingatkan entri dengan pos, parameter, dan waktu/periode sama; jangan menimpa diam-diam. Untuk impor kelak, gunakan kunci idempotensi dari sumber atau identitas rekaman sumber. Konflik harus masuk pemeriksaan admin.
- **Koreksi:** koreksi tidak boleh menghapus jejak nilai sebelumnya. Catatan koreksi perlu menyimpan ID catatan yang dikoreksi, alasan, admin, waktu koreksi, dan nilai pengganti; riwayat perlu membedakan catatan aktif dari catatan yang telah dikoreksi/ditarik. API sekarang hanya menambah pengukuran dan belum menyediakan workflow koreksi/penarikan.
- **Validasi nilai:** nilai harus numerik, nonnegatif, dan presisinya mengikuti batas API (maksimal dua angka desimal). Nilai di luar rentang wajar tidak boleh otomatis dipangkas; kebijakan validasi/range fisik perlu ditentukan per alat atau ditandai untuk pemeriksaan.

## 8. Sumber, pemeriksaan, dan pemisahan latihan

Setiap pengukuran operasional perlu dapat ditelusuri ke sumber: petugas/catatan lapangan, dokumen pembacaan, stasiun/alat, atau feed resmi beserta referensi rekamannya. `source_name` yang ada pada master pos adalah keterangan sumber tingkat pos, bukan bukti sumber untuk tiap pembacaan atau sumber ambang.

Admin terautentikasi saat ini bertindak sebagai pencatat. Kontrak minimum mengharuskan admin memastikan pos/parameter, waktu atau periode, satuan, datum untuk AWLR, sumber, dan status operasional/latihan sebelum menyimpan. Data yang diragukan harus ditandai menunggu pemeriksaan dan tidak dipakai menghitung status. Peran pemeriksa/penyetuju terpisah belum dibuktikan oleh implementasi; apakah satu admin boleh mencatat sekaligus mengesahkan perlu diputuskan.

Data latihan harus jelas dipisahkan dari data operasional di UI/API dan tidak boleh muncul di endpoint publik, ringkasan status, atau laporan operasional. Beri label eksplisit `training/test` dan lingkungan/ruang penyimpanan terpisah; jangan mengandalkan nama pos atau catatan bebas sebagai pembeda. Migration yang diperiksa tidak menambahkan seed pos/pengukuran. Tes API yang membuat data harus memakai fixture yang dapat diisolasi/dibersihkan sesuai konfigurasi tes, bukan menjalankan data latihan pada database operasional.

## 9. Dukungan skema/API saat ini

| Kebutuhan | Dukungan saat ini | Bukti implementasi | Kesenjangan |
|---|---|---|---|
| Identitas dan tipe pos | Sebagian didukung | `monitoring_stations.id`, nama, area, alamat, koordinat, `station_type` (`awlr`, `arr`, `awlr_arr`, `cctv`) di migration 004; daftar/detail pos dan validasi jenis di API monitoring | Tidak ada identitas alat/seri terpisah untuk pos gabungan; metadata peralatan dan pemilik sumber belum terstruktur |
| Tinggi muka air dalam cm | Didukung dengan metadata opsional | Migration 005 menambah acuan, sumber dokumen, dan waktu verifikasi pos; catatan baru memerlukan sumber serta klasifikasi | Identitas alat, bukti kalibrasi, versi dan masa berlaku acuan masih perlu dikelola |
| Ambang per pos | Didukung dengan syarat verifikasi | API mewajibkan tiga ambang berurutan, sumber ambang, serta acuan muka air lengkap dan terverifikasi | Masa berlaku, datum/versi yang dikaitkan ke setiap revisi ambang, serta persetujuan terpisah belum disimpan |
| Curah hujan mm | Didukung untuk catatan baru | `period_start`/`period_end` disimpan dan wajib di form/API; rentang ditampilkan pada detail | Interval baku ARR belum ditetapkan; periode harus bersumber dari catatan alat/petugas |
| Waktu observasi dan pencatatan | Didukung | `measured_at`, periode hujan, `created_at`, dan `recorded_by_admin_id`; DB UTC dan API WIB/+07:00; UI memisahkan waktu pengamatan/periode dan pencatatan | Tidak ada kebijakan selisih maksimum waktu observasi dengan waktu pencatatan |
| Admin dan sumber | Didukung untuk input baru | Endpoint memerlukan bearer admin; sumber per pengukuran wajib; admin dan waktu server disimpan | Bukti lampiran serta pemeriksa/keputusan approval terpisah belum tersedia |
| Kosong/kedaluwarsa | Didukung secara konservatif | Status tidak diketahui bila acuan/ambang/sumber/kesegaran tidak lengkap; state data menunjukkan kosong, legacy tak terklasifikasi, belum dikonfigurasi, atau stale | Batas kesegaran harus ditetapkan pengelola; data lama tidak otomatis dianggap operasional |
| Duplikat/koreksi | Didukung untuk pencatatan manual | Konflik aktif mengembalikan HTTP 409; koreksi append-only menautkan ID, alasan, admin dan waktu, serta menandai catatan sebelumnya superseded | Idempotency key impor dan alur penarikan admin belum tersedia |
| Latihan vs operasional | Didukung sebagai klasifikasi catatan baru | Field eksplisit latihan/operasional; endpoint publik mengecualikan latihan; metadata legacy kosong tetap tidak terklasifikasi | Pemisahan lingkungan tes dan database operasional tetap tanggung jawab konfigurasi deployment |
| Prakiraan BMKG | Terpisah dari pengukuran hidrologi | Integrasi prakiraan cuaca menggunakan API prakiraan BMKG dan kode wilayah administratif | Bukan nilai pengamatan ARR/AWLR atau sumber ambang; tidak memenuhi kontrak pengukuran hidrologi |

### File implementasi yang diperiksa

- `database/migrations/004_create_monitoring_stations.sql`
- `backend/src/monitoring_api.php`
- `backend/public/api/admin/water-level-measurements.php`
- `backend/public/api/admin/rainfall-measurements.php`
- `docs/api-contract.md`, bagian pos pemantauan
- `frontend/lib/models/admin_monitoring_station.dart`
- `frontend/lib/screens/admin_stations_screen.dart` (form input admin dan catatan periode hujan)
- `docs/BRD_Sistem_Peringatan_Dini_Banjir_Sumatera_Barat.docx` dan `docs/implementation_plan.md`

## 10. Implementasi pencatatan manual

1. `monitoring_stations` menyimpan uraian acuan muka air, sumber dokumen, waktu verifikasi, sumber ambang, dan batas kesegaran opsional. Ambang hanya diterima bila lengkap, bersumber, dan memiliki acuan terverifikasi; nilai resmi tetap harus dimasukkan pengelola dari dokumen yang sah.
2. Pengukuran hujan baru wajib memiliki awal dan akhir periode, sumber/catatan sumber, serta klasifikasi latihan/operasional. Periode ditampilkan bersama waktu pengamatan dan pencatatan.
3. Pengukuran baru menyimpan sumber per catatan dan klasifikasi eksplisit. Nilai lama dengan metadata tambahan `NULL` dipertahankan serta ditandai belum terklasifikasi; tidak diisi dengan asumsi dan tidak dipakai menghitung status muka air.
4. Duplikat aktif pada waktu/periode yang sama menghasilkan HTTP 409. Koreksi menambahkan catatan baru dengan tautan `supersedes_id`, alasan, admin, dan waktu pencatatan, lalu menandai catatan lama `superseded` dalam transaksi yang sama.
5. Endpoint publik mengecualikan data latihan dan catatan yang sudah dikoreksi/ditarik. Status muka air tetap tidak diketahui tanpa datum, sumber ambang, dan batas kesegaran yang terisi, serta data aktif yang terklasifikasi operasional dan bersumber.
6. Pemeriksaan/approval terpisah, kebijakan kesegaran resmi, versi/masa berlaku referensi serta ambang, dan identitas alat masih memerlukan keputusan pengelola. Implementasi tidak menetapkan nilai resmi atau integrasi otomatis.

## 11. Kandidat sumber otomatis: hasil verifikasi dokumentasi

| Kandidat resmi | Yang dapat dibuktikan dari dokumentasi | Cakupan Sumbar dan batasan | Penilaian untuk kontrak hidrologi |
|---|---|---|---|
| BMKG API Pertukaran Data AWS Center | Dokumentasi resmi menyebut API JSON, alat `arg`, `aws`, `aaws`, `asrs`, `iklimmikro`, `awsship`; token akun diperlukan; rentang satu request maksimal 24 jam. | Dokumentasi yang ditinjau tidak membuktikan stasiun/parameter yang tersedia khusus Sumbar, akses akun proyek, SLA, lisensi/penggunaan ulang, atau bahwa API ini menyediakan AWLR sungai. Perlu akun dan konfirmasi langsung daftar stasiun/parameter serta izin. | Kandidat untuk data meteorologi/penakar tertentu setelah akses dan cakupan dikonfirmasi; belum dapat dianggap sebagai feed operasional Sumbar atau sumber tinggi muka air. |
| BMKG Data Online | Portal resmi memungkinkan cek ketersediaan berdasarkan jenis stasiun, parameter, provinsi, kabupaten/kota, dan stasiun; perlu registrasi/login untuk unduh. Data yang ditampilkan portal beresolusi bulanan; kebutuhan resolusi lebih tinggi diminta lewat PTSP BMKG. | Ini merupakan portal layanan web, bukan bukti API integrasi otomatis. Resolusi bulanan yang dinyatakan tidak otomatis cocok untuk peringatan banjir waktu dekat. Ketersediaan spesifik stasiun Sumbar harus diperiksa di akun/portal dan permohonan data. | Saluran permintaan/unduh data historis, bukan feed real-time yang terbukti tersedia bagi aplikasi. |
| Ditjen SDA WRDC – Sebaran Pos Hidrologi | Halaman resmi menampilkan agregat sebaran pos hujan dan pos duga air secara nasional. | Halaman agregat yang diperiksa tidak menyediakan bukti endpoint API, akses data ukur per pos, cakupan Sumbar yang terverifikasi, atau ketentuan penggunaan feed. Keberadaan peta/halaman tidak membuktikan API. | Perlu klarifikasi akses data teknis kepada pengelola WRDC/BWS Sumatera V sebelum dipertimbangkan sebagai integrasi. |
| BMKG SATU PETA MKG Data API | Halaman resmi menyatakan ada Data API MKG dan menyebut data meteorologi/klimatologi seperti curah hujan. | Halaman ringkas yang diperiksa belum memberi spesifikasi endpoint, skema, autentikasi, cakupan stasiun Sumbar, syarat akses, atau lisensi pada materi yang dapat diverifikasi. | Kandidat awal saja; jangan membuat integrasi sampai dokumentasi teknis dan akses resmi didapat. |

Prakiraan cuaca terbuka BMKG yang digunakan aplikasi saat ini memiliki API publik per kode wilayah desa/kelurahan dan batas akses tertentu, tetapi produknya adalah **prakiraan cuaca**, bukan pengukuran hidrologi pos; ia tidak memenuhi kebutuhan pengamatan AWLR/ARR. Tidak ditemukan bukti resmi yang cukup untuk menyatakan sumber otomatis hidrologi Sumbar siap diintegrasikan. Cakupan harus dibuktikan dengan daftar pos/parameter dan akses yang benar-benar diberikan, bukan dengan halaman publik yang dapat dibuka.

### Sumber resmi

- [Panduan Penggunaan API Pertukaran Data AWS Center BMKG](https://apiaws.bmkg.go.id/) — token, tipe alat, batas waktu per request, dan endpoint data.
- [Portal Data Online BMKG](https://dataonline.bmkg.go.id/dataonline-home) — alur cek ketersediaan, registrasi/login, resolusi bulanan, dan permohonan data beresolusi lebih tinggi.
- [Ketersediaan Data Online BMKG](https://dataonline.bmkg.go.id/ketersediaandata) — pencarian per jenis stasiun, parameter, provinsi, kabupaten/kota, dan stasiun.
- [Data API SATU PETA MKG BMKG](https://gis.bmkg.go.id/portal/dataapi) — deskripsi umum API, belum cukup untuk menetapkan cakupan/akses operasional.
- [Sebaran Pos Hidrologi WRDC, Ditjen SDA](https://pdsda.sda.pu.go.id/landing/sebaran_pos_hidrologi) — informasi agregat pos hidrologi; halaman yang diperiksa bukan dokumentasi API.
- [Informasi BWS Sumatera V Padang](https://sda.pu.go.id/balai/bbwssumatera5/berita/detail/kegiatan-peningkatan-kinerja-petugas-pos-hidrologi-tahun-anggaran-2026) — membuktikan kegiatan petugas pos hidrologi di wilayah BWS Sumatera V, bukan endpoint data atau akses API.

## 12. Keputusan yang masih diperlukan

1. Datum/titik referensi vertikal dan dokumen pengesahan untuk setiap pos AWLR.
2. Otoritas, angka, periode berlaku, dan mekanisme pengesahan ambang tiap pos.
3. Interval pengamatan/akumulasi baku ARR (jika ada), serta siapa yang berwenang menetapkannya.
4. Batas kesegaran data per parameter/sumber dan perlakuan status operasional ketika data melampaui batas itu.
5. Apakah pemeriksaan harus dilakukan admin kedua atau pencatat boleh mengesahkan datanya sendiri.
6. Prosedur menangani duplikat, koreksi, dan penarikan data yang sudah pernah tampil.
7. Cara memisahkan data latihan dari operasional pada lingkungan dan hak akses proyek.
8. Sumber otomatis yang dipilih, cakupan stasiun Sumbar yang dikonfirmasi, kredensial/akses, format waktu/periode, SLA, dan ketentuan penggunaan ulang.

