import 'dart:typed_data';

class ReportService {
  ReportService._();

  static const maxPhotoBytes = 10 * 1024 * 1024;

  static String? validateLocation(String? value) {
    if (value == null || value.trim().length < 3) return 'Masukkan lokasi di Sumatra Barat (minimal 3 karakter).';
    return null;
  }

  static String? validateDescription(String? value) {
    if (value == null || value.trim().length < 10) return 'Deskripsi minimal 10 karakter agar kondisi jelas.';
    return null;
  }

  static String? validatePhoto(Uint8List? bytes) {
    if (bytes == null || bytes.isEmpty) return 'Pilih foto kondisi genangan.';
    if (bytes.length > maxPhotoBytes) return 'Ukuran foto maksimal 10 MB.';
    return null;
  }

  static double? parseFloodDepth(String? input) {
    final value = input?.trim().replaceAll(',', '.');
    if (value == null || value.isEmpty) return null;
    final depth = double.tryParse(value);
    return depth != null && depth > 0 ? depth : double.nan;
  }

  static String? validateFloodDepth(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final value = parseFloodDepth(input);
    if (value == null || value.isNaN) return 'Tinggi genangan harus berupa angka lebih dari 0 cm.';
    return null;
  }
}
