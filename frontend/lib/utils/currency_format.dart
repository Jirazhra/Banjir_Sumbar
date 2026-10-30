/// Formats an integer rupiah amount without changing its stored value.
String formatRupiah(int value) {
  final digits = value.toString();
  final grouped = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) grouped.write('.');
    grouped.write(digits[index]);
  }
  return 'Rp ${grouped.toString()}';
}
