import 'dart:convert';

import 'package:banjir_sumbar/models/weather_forecast.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('ikon Beranda memakai kode sesuai sumber dan fallback yang netral', () {
    WeatherForecastSlot slot(String source, int? code) => WeatherForecastSlot(
      localDateTime: DateTime.utc(2026, 11, 3, 12),
      weatherCode: code,
      description: 'Kondisi uji',
      source: source,
    );

    expect(
      weatherForecastAsset(slot('BMKG', 61)),
      'assets/weather/hujan_ringan.png',
    );
    expect(
      weatherForecastAsset(slot('Open-Meteo', 51)),
      'assets/weather/gerimis.png',
    );
    expect(
      weatherForecastAsset(slot('Open-Meteo', 55)),
      'assets/weather/gerimis_lebat.png',
    );
    expect(
      weatherForecastAsset(slot('Open-Meteo', 65)),
      'assets/weather/hujan_lebat.png',
    );
    expect(weatherForecastAsset(slot('BMKG', 4)), 'assets/weather/mendung.png');
    expect(
      weatherForecastAsset(slot('BMKG', 5)),
      'assets/weather/udara_kabur.png',
    );
    expect(weatherForecastAsset(slot('BMKG', 0)), 'assets/weather/cerah.png');
    expect(weatherForecastAsset(slot('BMKG', 1)), 'assets/weather/cerah.png');
    expect(weatherForecastAsset(slot('BMKG', 2)), 'assets/weather/berawan.png');
    expect(
      weatherForecastAsset(slot('Open-Meteo', 95)),
      'assets/weather/mendung.png',
    );
    expect(
      weatherForecastAsset(slot('Unknown source', 987)),
      'assets/weather/mendung.png',
    );
  });

  test(
    'model mempertahankan nilai nol dan kode tidak dikenal tetap netral',
    () {
      final slot = WeatherForecastSlot.fromJson({
        'local_datetime': '2026-10-26T09:00:00+07:00',
        'weather': 987,
        'weather_desc': 'Kondisi baru',
        't': 0,
        'hu': 0,
        'ws': 0,
        'tcc': 0,
      });
      expect(slot.temperatureCelsius, 0);
      expect(slot.humidityPercent, 0);
      expect(slot.windSpeedKph, 0);
      expect(slot.condition, WeatherCondition.unknown);
      expect(slot.description, 'Kondisi baru');
    },
  );

  test('kode BMKG hujan ringan memakai aset hujan cerah sambil mempertahankan deskripsi', () {
    final slot = WeatherForecastSlot.fromJson({
      'local_datetime': '2026-10-26T09:00:00+07:00',
      'weather': 61,
      'weather_desc': 'Hujan Ringan',
      't': 24,
    });
    expect(slot.condition, WeatherCondition.lightRain);
    expect(
      weatherConditionAsset(slot.condition),
      'assets/images/emojione_sun-behind-rain-cloud.png',
    );
    expect(slot.description, 'Hujan Ringan');
  });

  test('model membaca sumber dan ringkasan suhu Open-Meteo tanpa mengubah kode cuaca BMKG', () {
    final slot = WeatherForecastSlot.fromJson({
      'local_datetime': '2026-11-04T12:00:00+07:00',
      'weather': 61,
      'weather_desc': 'Hujan ringan',
      'temperature_min': 22,
      'temperature_max': 30,
      'source': 'Open-Meteo',
    });
    expect(slot.source, 'Open-Meteo');
    expect(slot.temperatureMinCelsius, 22);
    expect(slot.temperatureMaxCelsius, 30);
    expect(slot.temperatureCelsius, isNull);
    expect(slot.condition, WeatherCondition.lightRain);
  });

  test(
    'client meminta hierarki dan prakiraan melalui backend yang sama',
    () async {
      final paths = <String>[];
      final client = WeatherApiClient(
        baseUrl: 'http://127.0.0.1:8000',
        client: MockClient((request) async {
          paths.add(request.url.toString());
          if (request.url.path.endsWith('weather-locations.php')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'hierarchy': [
                  {'code': '13.71', 'name': 'Kota Padang', 'level': 'city'},
                  {
                    'code': '13.71.01',
                    'name': 'Padang Selatan',
                    'level': 'district',
                  },
                  {
                    'code': '13.71.01.1001',
                    'name': 'Belakang Pondok',
                    'level': 'village',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'location': {
                'code': '13.71.01.1001',
                'name': 'Belakang Pondok',
                'level': 'village',
                'parent_code': '13.71.01',
              },
              'source_published_at': '2026-10-26T00:00:00Z',
              'fetched_at': '2026-10-26T01:00:00Z',
              'stale': false,
              'forecasts': [
                {
                  'local_datetime': '2026-10-26T09:00:00+07:00',
                  'weather': 61,
                  'weather_desc': 'Hujan Ringan',
                  't': 0,
                  'hu': 80,
                  'ws': 0,
                },
              ],
            }),
            200,
          );
        }),
      );
      final hierarchy = await client.fetchLocationHierarchy('13.71.01.1001');
      final forecast = await client.fetchForecast('13.71.01.1001');
      expect(hierarchy.last.name, 'Belakang Pondok');
      expect(forecast.slots.single.temperatureCelsius, 0);
      expect(paths[0], contains('code=13.71.01.1001'));
      expect(paths[1], contains('weather-forecast.php?code=13.71.01.1001'));
    },
  );

  test(
    'client melaporkan error backend, tanpa mengganti data contoh',
    () async {
      final client = WeatherApiClient(
        baseUrl: 'http://127.0.0.1:8000',
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': false,
              'message': 'Prakiraan BMKG belum dapat dimuat.',
            }),
            502,
          ),
        ),
      );
      await expectLater(
        client.fetchForecast('13.71.01.1001'),
        throwsA(isA<WeatherApiException>()),
      );
    },
  );

  test('client mempertahankan pesan lokasi yang belum dilayani BMKG', () async {
    const message =
        'BMKG belum menyediakan prakiraan untuk desa/kelurahan yang dipilih.';
    final client = WeatherApiClient(
      baseUrl: 'http://127.0.0.1:8001',
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({'success': false, 'message': message}),
          404,
        ),
      ),
    );
    await expectLater(
      client.fetchForecast('13.06.01.2001'),
      throwsA(
        isA<WeatherApiException>().having(
          (error) => error.message,
          'message',
          message,
        ),
      ),
    );
  });
}
