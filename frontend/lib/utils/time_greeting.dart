/// Returns a time-based, non-personal greeting for the current WIB hour.
String greetingForWib(DateTime instant) {
  final hour = instant.toUtc().add(const Duration(hours: 7)).hour;
  if (hour >= 4 && hour < 10) return 'Selamat pagi';
  if (hour >= 10 && hour < 15) return 'Selamat siang';
  if (hour >= 15 && hour < 18) return 'Selamat sore';
  return 'Selamat malam';
}
