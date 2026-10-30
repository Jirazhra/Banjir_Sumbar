class DonationService {
  DonationService._();
  static int? parsePositiveRupiah(String input) {
    final normalized = input.replaceAll('.', '').replaceAll(',', '').trim();
    final amount = int.tryParse(normalized);
    return amount != null && amount > 0 ? amount : null;
  }
}
