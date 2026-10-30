# Pengelolaan status pendaftaran Volunteer

## Makna status

| Nilai API/database | Label admin | Makna |
| --- | --- | --- |
| `received` | Pendaftaran diterima sistem | Form berhasil diterima dan tersimpan; bukan keputusan seleksi. |
| `reviewing` | Sedang ditinjau | Admin sedang memeriksa pendaftaran. |
| `accepted` | Lolos seleksi | Keputusan final: pendaftar lolos. |
| `rejected` | Tidak lolos seleksi | Keputusan final: pendaftar tidak lolos. |

## Transisi yang diperbolehkan

- `received` → `reviewing`.
- `reviewing` → `accepted` atau `rejected`.
- `accepted` atau `rejected` → `reviewing` hanya dengan alasan minimal lima karakter dan konfirmasi eksplisit dari admin. Perubahan itu membuka kembali proses peninjauan; admin kemudian menetapkan hasil final baru dari `reviewing`.
- Transisi lain ditolak server. Status tidak dapat ditetapkan ulang ke nilai yang sama.

Setiap perubahan sukses mencatat status sebelumnya, status baru, ID admin, waktu UTC, dan alasan opsional. Alasan wajib ketika membuka kembali hasil final. Perubahan status dan insert riwayat dilakukan dalam satu transaksi. Detail serta riwayat hanya dikirim oleh endpoint admin ber-Bearer.

## Skema

Migration 008 sudah menyediakan kolom status saat ini, tetapi tidak menyimpan riwayat perubahan. Migration tambahan `015_create_volunteer_status_history.sql` menambah tabel riwayat; migration 016 menambah field identitas dan dokumen tanpa mengubah atau menghapus record pendaftaran lama. Jalankan runner migrasi terkait; keduanya memeriksa skema runtime dan aman dijalankan ulang.

Daftar/detail pendaftar dan perubahan status memerlukan permission `volunteer.manage` selain sesi admin. Migration tidak memberikan akses kepada semua admin. Grant hanya kepada admin yang ditunjuk dengan `backend/bin/grant-volunteer-access.php --admin-id=<ID> --granted-by-admin-id=<ID>`; prosedur dan akses berkas dijelaskan di `volunteer_identity_documents.md`.

Pada 2026-10-29, penyebab koneksi gagal adalah MySQL Laragon berhenti; backend memakai `127.0.0.1:3306`, database `banjir_sumbar`, dan PATH shell menunjuk PHP XAMPP. MySQL Laragon yang sudah ada pada `D:\laragon\data\mysql-8.4` dijalankan kembali tanpa membuat database atau akun. Dengan executable PHP Laragon, runner membuat tabel pada database proyek. Runner dijalankan ulang dan melaporkan tabel sudah tersedia. Pemeriksaan akhir menemukan seluruh kolom dan foreign key ke pendaftar/admin, satu record pendaftaran yang sudah ada tetap tersimpan, serta belum ada perubahan status baru.

## Tes manual di Chrome (Web)

1. Jalankan backend dan aplikasi Web terhadap database uji yang sudah menjalankan migration Volunteer 008–009 dan runner migration riwayat status.
2. Login sebagai admin aktif, buka menu Volunteer, lalu tab **Pendaftar** dan pilih record uji.
3. Pastikan `received` tampil sebagai **Pendaftaran diterima sistem**, sedangkan hasil seleksi tampil sebagai **Lolos seleksi** atau **Tidak lolos seleksi**.
4. Untuk record `received`, ubah ke **Sedang ditinjau** dan simpan. Muat ulang halaman detail; status harus tetap **Sedang ditinjau** dan satu catatan riwayat baru harus terlihat dengan nama admin, waktu, dan status lama/baru.
5. Ubah `reviewing` menjadi salah satu hasil seleksi. Periksa status dan riwayat setelah halaman detail dimuat ulang.
6. Dari status final, pilih **Sedang ditinjau**, masukkan alasan, simpan, dan konfirmasi dialog. Pastikan tanpa alasan atau tanpa konfirmasi perubahan ditolak, lalu pastikan riwayat mencatat alasan.
7. Coba panggil endpoint perubahan status tanpa Bearer (mis. DevTools Console/fetch atau klien HTTP) dan pastikan server membalas `401`. Permintaan publik tidak boleh mengembalikan daftar atau detail PII.
8. Hapus hanya record/program uji setelah pemeriksaan. Pengujian HP tetap ditunda.
