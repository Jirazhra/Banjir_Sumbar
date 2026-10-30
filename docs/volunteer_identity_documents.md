# Identitas dan dokumen pendaftaran Volunteer

## Dasar BRD dan kebijakan sementara

Mengacu pada BRD Sistem Peringatan Dini Banjir Sumatera Barat versi 2.1, UR-07, FR-08, tabel data Volunteer (Data pribadi, Data identitas, Data pendukung), dan bagian keamanan 7.2:

- Data pribadi yang dicantumkan: nama, tempat/tanggal lahir, telepon/WhatsApp, alamat/domisili, dan media sosial aktif. Form mengambil tempat lahir, tanggal lahir, dan media sosial selain field yang telah ada.
- UR-07 dan FR-08 menulis “KTP atau kartu mahasiswa/pelajar”, sementara baris tabel Data identitas memakai “KTP serta kartu mahasiswa/pelajar”. BRD belum menyelaraskan apakah satu atau kedua dokumen diperlukan.
- Surat izin orang tua/wali dan surat keterangan sehat dicantumkan sebagai data pendukung. BRD tidak secara eksplisit menetapkan kapan dokumen itu wajib, batas usia, atau kondisi yang membutuhkan izin wali.
- Karena kewajiban dan kondisi tersebut belum eksplisit, empat jenis dokumen disediakan opsional sementara. Tidak ada usia minimum atau aturan kelayakan yang ditambahkan oleh implementasi. Dokumen lama yang tidak memiliki unggahan tetap valid dan dapat dibaca.

Sebelum menjadikan dokumen wajib, pemilik produk perlu memperjelas konflik “atau/serta”, usia, dan aturan izin wali di BRD.

## Kontrak dan validasi unggahan

`POST /api/volunteer-registrations.php` menerima JSON tanpa dokumen atau multipart. Field multipart berkas:

| Field API | Jenis dokumen | Wajib saat ini |
| --- | --- | --- |
| `doc_ktp` | KTP | Tidak |
| `doc_student_card` | Kartu mahasiswa/pelajar | Tidak |
| `doc_guardian_permission` | Izin orang tua/wali | Tidak |
| `doc_health_certificate` | Surat keterangan sehat | Tidak |

File harus benar-benar terunggah, maksimal 5 MiB per file, 20 MiB total, dan berisi PDF/JPEG/PNG valid. Validasi server memeriksa MIME hasil deteksi dan signature/konten; ekstensi/nama dari browser tidak dipercaya. Tanggal lahir harus valid `YYYY-MM-DD` dan tidak di masa depan. Tempat lahir dan media sosial wajib sebagai data pribadi BRD; field tambahan tidak wajib untuk pendaftar lama.

PHP dev Laragon menggunakan `upload_max_filesize=10M`, `post_max_size=24M`, dan `max_file_uploads=4`. Batas aplikasi Volunteer tetap lebih ketat: 5 MiB per dokumen dan 20 MiB total. `post_max_size` memberi ruang untuk empat dokumen, field formulir, dan overhead multipart. Deployment harus memakai `fileinfo` dan OpenSSL; verifikasi nilai pada proses PHP yang melayani request, bukan hanya PHP CLI.

## Penyimpanan dan akses

Migration tambahan `016_volunteer_identity_documents.sql` menambahkan kolom PII baru nullable, tabel metadata dokumen, dan tabel permission admin. Runner `backend/bin/migrate-volunteer-identity-documents.php` memeriksa skema runtime dan aman dijalankan ulang. Migration tidak menghapus atau mengisi data lama.

PII tetap memakai AES-256-GCM dengan `volunteer_encryption_key` backend-only di `backend/config/config.local.php`. Bytes dokumen dienkripsi AES-256-GCM dengan key yang sama dan filename acak di `backend/storage/volunteer-private`, yang wajib berada di luar `backend/public`. Hanya `GET /api/admin/volunteer-documents.php?id=<id>` yang menyajikan bytes: perlu Bearer di header dan permission `volunteer.manage`. Tidak ada token pada query atau URL berkas publik. Daftar/detail/status pendaftar juga memerlukan permission khusus. API publik program tidak mengembalikan data pendaftar.

Jalankan migrasi dengan Laragon PHP:

```powershell
& 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' backend/bin/migrate-volunteer-identity-documents.php
```

Berikan kewenangan secara eksplisit untuk admin yang ditunjuk, setelah memastikan ID target dan pemberi kewenangan:

```powershell
& 'D:\laragon\bin\php\php-8.3.33-Win32-vs16-x64\php.exe' backend/bin/grant-volunteer-access.php --admin-id=<ID-TARGET> --granted-by-admin-id=<ID-PEMBERI>
```

Perintah grant tidak dijalankan otomatis oleh migration atau tes. Pencatatan pendaftar dan metadata berkas memakai transaksi DB; bila penyimpanan atau insert dokumen gagal, transaksi dibatalkan dan file terenkripsi yang sudah dibuat pada request tersebut dihapus.

## Tes manual di Chrome (Web)

1. Jalankan backend dan Web ke database proyek yang telah menjalankan migration 008, 009, 015, dan runner migration 016. Siapkan admin aktif yang secara khusus diberi `volunteer.manage` melalui CLI.
2. Sebagai pengguna umum, buka Volunteer, pilih program yang pendaftarannya dibuka, lalu buka detail dan formulir.
3. Isi data sintetis: tempat lahir, tanggal melalui date picker, media sosial, dan field yang sudah ada. Pastikan tanggal masa depan tidak dapat dipilih. Coba kirim dengan seluruh dokumen kosong; pendaftaran seharusnya tetap bisa dikirim.
4. Pilih berkas PDF/JPEG/PNG sintetis untuk setiap jenis opsional. Pastikan nama berkas terlihat. Kirim; server harus menerima berkas valid. Coba juga berkas di atas 5 MiB atau format palsu untuk memeriksa penolakan dan bahwa pilihan/isian tetap ada setelah gagal.
5. Sebagai admin tanpa `volunteer.manage`, pastikan daftar/detail PII, status, dan endpoint dokumen menerima 403. Sebagai admin berizin, buka detail dan periksa tempat/tanggal lahir, media sosial, metadata berkas, preview dokumen, status, dan riwayat.
6. Pastikan endpoint dokumen gagal tanpa Bearer/permission. Dalam DevTools Network token hanya ada pada header Authorization; tidak ada link publik ke file.
7. Ubah status sesuai transisi di `volunteer_status_management.md`, muat ulang halaman, dan pastikan status serta riwayat tetap tersimpan. HP belum diuji.

Tes integrasi otomatis memakai identitas dan PDF sintetis, lalu menghapus program, pendaftar, riwayat, metadata/berkas sintetis, sesi, rate-limit key tes, dan grant sementara jika tes yang membuatnya.
