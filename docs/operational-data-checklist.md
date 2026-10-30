# Checklist Verifikasi Data Operasional

## Tujuan dan batas

Checklist ini mencatat pemeriksaan metadata baca-saja pada database proyek banjir_sumbar tanggal 2026-10-29. Tidak ada data, koordinat, threshold, sumber, status operasi, atau kelayakan yang diubah atau disimpulkan dari keberadaan record.

Semua hasil “Belum terverifikasi” berarti pemeriksaan ini hanya memastikan field/metadata tersimpan atau kosong. Tidak ada dokumen sumber primer, data sensor, konfirmasi pemilik lokasi, atau pemeriksaan lapangan yang ditinjau untuk mengesahkan record.

## Acuan

- BRD Sistem Peringatan Dini Banjir Sumatera Barat versi 2.1 (2026), khususnya stakeholder Dinas SDA dan Bina Konstruksi Sumatera Barat, BMKG, BPBD; cakupan lokasi pemantauan/evakuasi; FR-04/05; dan keterangan bahwa data awal mengikuti sumber resmi yang tersedia.
- Field sumber, waktu, status, wilayah, koordinat, ambang, dan kapasitas pada skema database proyek. Keberadaan field/label bukan bukti sumber resmi.
- Untuk setiap record, pemeriksaan lanjutan perlu mencocokkan ID dengan dokumen sumber atau log asli pemilik data. Jangan mengubah record sampai hasil dan persetujuan pemilik data dicatat.

## Pos pemantauan

| ID record | Informasi/metadata yang diperiksa | Sumber/acuan yang perlu dicocokkan | Tanggal pemeriksaan | Hasil |
| --- | --- | --- | --- | --- |
| station-2b0127f7057796acdfa51261 | Jenis ARR; koordinat dan label sumber terisi; tiga nilai ambang terisi; metadata referensi muka air dan sumber ambang kosong. Nilai koordinat/ambang tidak disalin ke checklist ini. Periksa identitas pos, wilayah, lokasi, pemilik sensor, satuan/periode, dan dasar ambang. | BRD v2.1 FR-04 dan stakeholder hidrologi Dinas SDA dan Bina Konstruksi; minta dokumen/log pemilik pos yang menyebut ID ini. Label sumber di DB belum dicocokkan ke bukti primer. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| station-903a59a7f1193efd71817e24 | Jenis AWLR; koordinat dan label sumber terisi; referensi muka air, sumber referensi, dan tanggal verifikasi referensi tercatat; tiga nilai ambang dan sumber ambang kosong. Keberadaan tanggal/label belum membuktikan validasi independen. | BRD v2.1 FR-05 dan stakeholder hidrologi; cocokkan referensi, sensor, ambang yang disetujui, satuan, dan rentang dengan sumber asli pemilik data. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| station-96ea927f8cd40a8f8521add8 | Jenis AWLR; koordinat dan label sumber terisi; metadata referensi muka air, sumber referensi, tanggal verifikasi, nilai ambang, dan sumber ambang kosong. Periksa identitas, wilayah, sumber sensor, ambang, serta status aktif. | BRD v2.1 FR-05 dan pemilik data hidrologi yang berwenang; butuh record sumber primer yang secara eksplisit menunjuk ID ini. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |

## Pengukuran hidrologi

| ID record | Informasi/metadata yang diperiksa | Sumber/acuan yang perlu dicocokkan | Tanggal pemeriksaan | Hasil |
| --- | --- | --- | --- | --- |
| Water level 6 — station-96ea927f8cd40a8f8521add8 | Waktu tercatat; label sumber kosong; flag training NULL; record berstatus active. Periksa nilai dan satuan pada sumber, waktu/zona waktu, metode, sensor, dan alasan status training yang belum diisi. | BRD v2.1 FR-04/05 dan log pembacaan asli dari pemilik sensor/instansi; field source_name yang kosong tidak dapat menjadi bukti asal pengukuran. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| Water level 20 — station-96ea927f8cd40a8f8521add8 | Waktu dan label sumber tercatat; flag is_training bernilai true; record berstatus active. Periksa log asli dan penetapan training. Jangan anggap pengukuran ini operasional hanya karena status record active. | BRD v2.1 FR-04/05; cocokkan ID, nilai/satuan, waktu, dan flag training dengan log pemilik data. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| Water level 29 — station-903a59a7f1193efd71817e24 | Waktu dan label sumber tercatat; flag is_training bernilai true; record berstatus active. Periksa log asli dan penetapan training. Jangan anggap pengukuran ini operasional hanya karena status record active. | BRD v2.1 FR-04/05; cocokkan ID, nilai/satuan, waktu, dan flag training dengan log pemilik data. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| Rainfall 5 — station-2b0127f7057796acdfa51261 | Waktu tercatat; label sumber dan period_start/period_end kosong; flag training NULL; record berstatus active. Periksa nilai/satuan, durasi akumulasi, waktu lokal/UTC, dan asal pencatatan sebelum menyebutnya intensitas hujan. | BRD v2.1 FR-04 serta catatan ARR asli dari pemilik alat/instansi; perlu periode pengamatan untuk menafsirkan nilai. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |

## Titik dan pos evakuasi

| ID record | Informasi/metadata yang diperiksa | Sumber/acuan yang perlu dicocokkan | Tanggal pemeriksaan | Hasil |
| --- | --- | --- | --- | --- |
| evac-12831bd6c6deddab47db5f02 | Jenis post; metadata alamat, area, kecamatan, koordinat, kapasitas, kontak, jam operasi, status operasional, dan label sumber terisi. Nilai tidak disalin ke checklist ini. Periksa kecocokan nama/ID dengan lokasi sebenarnya, koordinat, akses, daya tampung, kontak aktif, jam, status kesiapan, dan bukti tanggal pemeriksaan. | BRD v2.1 FR-05 dan konfirmasi tertulis/publikasi pemilik fasilitas, BPBD, atau pemerintah daerah yang berwenang. Label sumber DB belum dicocokkan dengan bukti; kapasitas/status tidak dianggap layak hanya karena terisi. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |
| evac-841049fbfbc474dfe6a0de7a | Jenis evacuation_point; metadata alamat, area, kecamatan, dan koordinat terisi. Metadata kapasitas, kontak, jam operasi, status operasional, dan label sumber kosong. Nilai koordinat/lokasi tidak disalin. Periksa keberadaan fisik, akses, kapasitas, kontak, status kesiapan, dan penanggung jawab. | BRD v2.1 FR-05 dan konfirmasi pemilik lokasi/BPBD/pemerintah daerah. Diperlukan bukti yang menyebut titik ini secara spesifik; koordinat/record saja tidak membuktikan kelayakan. | 2026-10-29 (metadata DB, baca-saja) | **Belum terverifikasi.** |

## Cara menyelesaikan verifikasi

1. Pemilik data menunjuk sumber primer dan petugas pemeriksa untuk setiap ID.
2. Periksa identitas dan lokasi record terhadap sumber primer. Catat tanggal sumber, tanggal pemeriksaan, nama/organisasi pemeriksa, dan referensi dokumen; jangan menaruh data pribadi di log audit.
3. Untuk pengukuran, catat satuan, interval/periode, zona waktu, perangkat/metode, sumber, flag training, dan kebijakan stale/correction. Nilai training tetap dibedakan dari operasi.
4. Untuk evakuasi, konfirmasi kelayakan langsung dengan pemilik fasilitas/petugas berwenang. Isi kapasitas/kontak/jam/status hanya bila sumber dapat ditelusuri.
5. Setelah pemilik data menyetujui hasil, perubahan database dilakukan pada tahap terpisah dengan audit trail. Checklist ini sendiri tidak mengubah record.
