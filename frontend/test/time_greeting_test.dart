import 'package:banjir_sumbar/utils/time_greeting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('greeting follows WIB time boundaries', () {
    expect(greetingForWib(DateTime.utc(2026, 1, 1, 21)), 'Selamat pagi');
    expect(greetingForWib(DateTime.utc(2026, 1, 1, 3)), 'Selamat siang');
    expect(greetingForWib(DateTime.utc(2026, 1, 1, 9)), 'Selamat sore');
    expect(greetingForWib(DateTime.utc(2026, 1, 1, 12)), 'Selamat malam');
  });
}
