# Database migrations

## Laporan masyarakat: timestamp

Kolom waktu pada tabel `reports` memakai `DATETIME` dengan konvensi penyimpanan
UTC. MySQL `DATETIME` tidak menyimpan zona waktu, jadi setiap koneksi backend
harus menetapkan zona sesi `+00:00` dan mengirim nilai UTC.

Waktu kejadian yang dipilih pada formulir dinyatakan sebagai WIB
(`Asia/Jakarta`, UTC+07:00). Backend harus menafsirkan input tersebut dalam
zona `Asia/Jakarta`, mengonversinya ke UTC sebelum menyimpan ke `occurred_at`,
dan mengonversi kembali dari UTC ke `Asia/Jakarta` saat menyajikannya ke
frontend. Jangan menambahkan atau mengurangi tujuh jam pada nilai yang sudah
memiliki offset zona waktu.

`created_at` adalah waktu laporan diterima server (padanan `reportedAt` pada
model Flutter). `updated_at` diperbarui otomatis oleh MySQL. Keduanya juga
disimpan dan dikirim dalam UTC; tampilan untuk pengguna dikonversi ke WIB.

Tinggi genangan boleh `NULL`; bila diisi, nilainya harus lebih besar dari nol,
sesuai validasi formulir Flutter. Foto wajib pada laporan baru dan batas ukuran
10 MiB mengikuti validasi frontend.
