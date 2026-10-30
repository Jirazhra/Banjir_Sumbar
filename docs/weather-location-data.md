# Referensi kode lokasi prakiraan BMKG

File [`backend/data/west-sumatra-weather-locations.json`](../backend/data/west-sumatra-weather-locations.json) memuat hierarki wilayah administratif Provinsi Sumatera Barat yang dipakai endpoint lokasi cuaca. Data hanya memuat kabupaten/kota, kecamatan, dan desa/kelurahan; kode provinsi `13` menjadi induk implisit untuk 19 kabupaten/kota.

## Sumber dan versi

- Dokumentasi [Prakiraan Cuaca Terbuka BMKG](https://data.bmkg.go.id/prakiraan-cuaca/) menyatakan kode tingkat IV ADM4 mengacu pada Kepmendagri Nomor 100.1.1-6117 Tahun 2022, memberi contoh kode `31.71.03.1001`, dan menerbitkan prakiraan pada tingkat desa/kelurahan.
- Daftar nama/kode yang dipakai berasal dari [cahyadsn/wilayah `db/wilayah.sql`](https://github.com/cahyadsn/wilayah/blob/master/db/wilayah.sql), yang menyatakan Kepmendagri Nomor 300.2.2-2138 Tahun 2025 dan pembaruan terakhir 13 Februari 2026. Salinan sumber yang dipakai saat membangun daftar memiliki SHA-256 `C4C3396D9380D4EDEE072AF1D9DFF83573B574D7CD00A6562CF82E200E954031`.
- Kode dicocokkan dengan arsip [cahyadsn/wilayah `db/archive/wilayah_2023.sql`](https://github.com/cahyadsn/wilayah/blob/master/db/archive/wilayah_2023.sql), yang menyatakan Kepmendagri Nomor 100.1.1-6117 Tahun 2022 dan pembaruan terakhir 25 Mei 2025. SHA-256 snapshot arsip: `DC105D79C39430DA9EB3666E62F18818DF3ED4A308121D1C219B2E697BFC2978`.
- Perbandingan penuh kedua snapshot untuk Provinsi 13 mencakup 1.464 entri termasuk provinsi; kumpulan kodenya identik (tidak ada kode ditambah atau hilang). Sebanyak 87 nama berubah di snapshot lebih baru. Karena itu kode ADM4 yang dipakai BMKG tetap berasal dari hierarki 2022 yang cocok, sementara nama tampilannya memakai nama pada data administratif lebih baru. Sumber tersebut adalah transkripsi terbuka dari keputusan Kemendagri; untuk aturan perubahan, rujukan utamanya tetap keputusan pemerintah dan dokumentasi BMKG.

## Cakupan dan validasi

Rekap sumber untuk Sumatera Barat adalah 12 kabupaten, 7 kota, 179 kecamatan, 230 kelurahan, dan 1.035 desa. Daftar berisi 1.463 entri tingkat kabupaten/kota sampai desa/kelurahan. Tes PHP memeriksa jumlah tersebut, kode unik, kode provinsi, dan hubungan parent langsung di seluruh hierarki. Tidak ada kode wilayah di luar Provinsi 13 yang diteruskan ke BMKG.

Kode desa/kelurahan hanya diminta ke BMKG setelah pengguna memilih satu lokasi. Cache cuaca dipisahkan menurut kode ADM4. Bila BMKG menjawab HTTP 404 untuk lokasi yang terdaftar, API menampilkan bahwa prakiraan belum tersedia untuk desa/kelurahan tersebut; API tidak beralih ke lokasi lain.

Daftar ini merepresentasikan seluruh hierarki administratif yang tersedia pada snapshot sumber, bukan klaim bahwa BMKG saat ini menerbitkan data cuaca untuk setiap desa/kelurahan. Ketersediaan cuaca hanya dapat dipastikan per kode melalui respons BMKG.
