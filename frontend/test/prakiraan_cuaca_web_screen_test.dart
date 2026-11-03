import 'dart:convert';

import 'package:banjir_sumbar/models/app_preferences.dart';
import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/app_preferences_repository.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _cityA = {
  'code': '13.71',
  'name': 'Kota Padang',
  'level': 'city',
};
const _districtA = {
  'code': '13.71.01',
  'name': 'Padang Selatan',
  'level': 'district',
  'parent_code': '13.71',
};
const _villageA = {
  'code': '13.71.01.1001',
  'name': 'Belakang Pondok',
  'level': 'village',
  'parent_code': '13.71.01',
};
const _cityB = {
  'code': '13.72',
  'name': 'Kota Solok',
  'level': 'city',
};
const _districtB = {
  'code': '13.72.01',
  'name': 'Lubuk Sikarah',
  'level': 'district',
  'parent_code': '13.72',
};
const _villageB = {
  'code': '13.72.01.1002',
  'name': 'Kampung Jawa',
  'level': 'village',
  'parent_code': '13.72.01',
};

Map<String, Object?> _slot(
  String dateTime,
  String description,
  int temperature,
) => {
  'local_datetime': dateTime,
  'weather': description == 'Hujan Ringan' ? 61 : 3,
  'weather_desc': description,
  'source': 'BMKG',
  't': temperature,
  'hu': 80,
  'ws': 4,
  'wd': 'Barat',
  'tcc': 65,
  'vs_text': '10 km',
};

Map<String, Object?> _forecast(String code, String name) => {
  'success': true,
  'location': {
    'code': code,
    'name': name,
    'level': 'village',
    'parent_code': code == _villageB['code'] ? _districtB['code'] : _districtA['code'],
  },
  'source_published_at': '2026-11-03T01:00:00Z',
  'fetched_at': '2026-11-03T02:00:00Z',
  'stale': false,
  'forecasts': [
    _slot('2026-11-04T09:00:00+07:00', 'Berawan', 25),
    _slot('2026-11-04T15:00:00+07:00', 'Hujan Ringan', 23),
    _slot('2026-11-05T12:00:00+07:00', 'Berawan', 27),
  ],
};

class _MemoryPreferences implements AppPreferencesRepository {
  AppPreferences value = const AppPreferences();
  @override
  Future<AppPreferences> load() async => value;
  @override
  Future<void> save(AppPreferences preferences) async => value = preferences;
}

http.Response _ok(Object value) => http.Response(jsonEncode(value), 200);

http.Response _locationsResponse(http.Request request) {
  final query = request.url.queryParameters;
  if (query.containsKey('code')) {
    final useB = query['code'] == _villageB['code'];
    return _ok({
      'success': true,
      'hierarchy': useB
          ? [_cityB, _districtB, _villageB]
          : [_cityA, _districtA, _villageA],
    });
  }
  final parent = query['parent_code'];
  if (parent == _cityA['code']) {
    return _ok({'success': true, 'locations': [_districtA]});
  }
  if (parent == _districtA['code']) {
    return _ok({'success': true, 'locations': [_villageA]});
  }
  if (parent == _cityB['code']) {
    return _ok({'success': true, 'locations': [_districtB]});
  }
  if (parent == _districtB['code']) {
    return _ok({'success': true, 'locations': [_villageB]});
  }
  return _ok({'success': true, 'locations': [_cityA, _cityB]});
}

WeatherApiClient _weatherClient({
  required Future<http.Response> Function(http.Request) handler,
}) => WeatherApiClient(
  baseUrl: 'http://127.0.0.1:8001',
  client: MockClient(handler),
);

Widget _screen({
  required WeatherApiClient api,
  AppPreferencesController? preferences,
  ValueChanged<String>? onNavigate,
}) {
  final screen = PrakiraanCuacaWebScreen(
    apiClient: api,
    onNavigate: onNavigate,
  );
  final app = MaterialApp(home: screen);
  return preferences == null
      ? app
      : AppPreferencesScope(controller: preferences, child: app);
}

void main() {
  testWidgets('pergantian kota, kecamatan, desa tersimpan di preferensi', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = _MemoryPreferences();
    final preferences = AppPreferencesController(repository);
    await preferences.initialized;
    final requestedForecastCodes = <String>[];
    final client = _weatherClient(
      handler: (request) async {
        if (request.url.path.endsWith('weather-locations.php')) {
          return _locationsResponse(request);
        }
        if (request.url.path.endsWith('weather-forecast.php')) {
          final code = request.url.queryParameters['code']!;
          requestedForecastCodes.add(code);
          return _ok(_forecast(
            code,
            code == _villageB['code'] ? 'Kampung Jawa' : 'Belakang Pondok',
          ));
        }
        return http.Response('{}', 404);
      },
    );
    addTearDown(preferences.dispose);
    await tester.pumpWidget(_screen(api: client, preferences: preferences));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('forecast-web-city')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kota Solok').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('forecast-web-district')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lubuk Sikarah').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('forecast-web-village')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kampung Jawa').last);
    await tester.pumpAndSettle();

    expect(preferences.value.weatherLocationCode, _villageB['code']);
    expect(preferences.value.weatherLocationName, contains('Kota Solok'));
    expect(requestedForecastCodes.last, _villageB['code']);
    expect(find.textContaining('Kampung Jawa, Lubuk Sikarah, Kota Solok'), findsOneWidget);
  });

  testWidgets('hari dan slot jam mengubah detail sesuai waktu WIB API', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = _weatherClient(
      handler: (request) async => request.url.path.endsWith('weather-locations.php')
          ? _locationsResponse(request)
          : _ok(_forecast(_villageA['code']!, 'Belakang Pondok')),
    );
    await tester.pumpWidget(_screen(api: client));
    await tester.pumpAndSettle();

    expect(find.text('09:00 WIB'), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-condition')), findsOneWidget);
    expect(find.text('Berawan'), findsWidgets);
    await tester.tap(find.byKey(const Key('forecast-web-slot-2026-11-04T15:00:00.000Z')));
    await tester.pumpAndSettle();
    expect(find.text('15:00 WIB'), findsOneWidget);
    expect(find.text('Hujan Ringan'), findsWidgets);
    await tester.tap(find.byKey(const Key('forecast-web-day-2026-11-05')));
    await tester.pumpAndSettle();
    expect(find.text('12:00 WIB'), findsOneWidget);
    final selectedDayText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('forecast-web-day-2026-11-05')),
        matching: find.text('Kamis, 5 November'),
      ),
    );
    expect(selectedDayText.data, 'Kamis, 5 November');
    final selectedDateTime = tester.widget<Text>(
      find.byKey(const Key('forecast-web-selected-time')),
    );
    expect(selectedDateTime.data, contains('Kamis, 5 November'));
    expect(selectedDateTime.data, contains('12:00 WIB'));
    expect(find.byKey(const Key('forecast-web-attribution')), findsOneWidget);
  });

  testWidgets('kegagalan prakiraan dapat dicoba ulang tanpa data pengganti', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var attempts = 0;
    final client = _weatherClient(
      handler: (request) async {
        if (request.url.path.endsWith('weather-locations.php')) {
          return _locationsResponse(request);
        }
        attempts++;
        if (attempts == 1) {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'BMKG belum menyediakan prakiraan untuk lokasi ini.',
            }),
            404,
          );
        }
        return _ok(_forecast(_villageA['code']!, 'Belakang Pondok'));
      },
    );
    await tester.pumpWidget(_screen(api: client));
    await tester.pumpAndSettle();
    expect(find.text('BMKG belum menyediakan prakiraan untuk lokasi ini.'), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-temperature')), findsNothing);
    await tester.tap(find.byKey(const Key('forecast-web-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forecast-web-detail')), findsOneWidget);
    expect(attempts, 2);
  });

  testWidgets('navigasi dari Beranda membuka halaman Web dan kembali ke Web', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = _weatherClient(
      handler: (request) async => request.url.path.endsWith('weather-locations.php')
          ? _locationsResponse(request)
          : _ok(_forecast(_villageA['code']!, 'Belakang Pondok')),
    );
    final other = MockClient((request) async {
      if (request.url.path.endsWith('alerts.php')) {
        return _ok({'success': true, 'alerts': []});
      }
      if (request.url.path.endsWith('news.php')) {
        return _ok({'success': true, 'news': []});
      }
      if (request.url.path.endsWith('stations.php')) {
        return _ok({'success': true, 'stations': []});
      }
      return _ok({'success': true});
    });
    addTearDown(other.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeWebScreen(
          newsApiClient: NewsApiClient(client: other),
          alertApiClient: AlertApiClient(client: other),
          weatherApiClient: api,
          monitoringStationApiClient: MonitoringStationApiClient(
            client: other,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-web-nav-Prakiraan Cuaca')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('forecast-web-screen')), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-sidebar-header')), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-logo')), findsOneWidget);
    await tester.tap(find.byKey(const Key('forecast-web-nav-Beranda')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-web-screen')), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-screen')), findsNothing);
  });

  testWidgets('layout sempit menempatkan footer setelah konten yang di-scroll', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = _weatherClient(
      handler: (request) async => request.url.path.endsWith('weather-locations.php')
          ? _locationsResponse(request)
          : _ok(_forecast(_villageA['code']!, 'Belakang Pondok')),
    );
    await tester.pumpWidget(_screen(api: client));
    await tester.pumpAndSettle();
    final scroll = find.byKey(const Key('forecast-web-scroll'));
    final footer = find.byKey(const Key('forecast-web-footer'));
    expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
    expect(find.byKey(const Key('forecast-web-sidebar-header')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('forecast-web-footer-contacts')));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const Key('forecast-web-footer-contacts')));
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(844));
    expect(tester.takeException(), isNull);
  });
}
