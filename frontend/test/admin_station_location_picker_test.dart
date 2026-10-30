import 'dart:convert';

import 'package:banjir_sumbar/models/admin_monitoring_station.dart';
import 'package:banjir_sumbar/screens/admin_stations_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:banjir_sumbar/services/admin_map_location_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

class _LocationProvider implements AdminMapLocationProvider {
  int calls = 0;
  bool denied = false;

  @override
  Future<LatLng> currentPosition() async {
    calls++;
    if (denied) {
      throw const AdminAuthException('Izin lokasi perangkat ditolak.');
    }
    return const LatLng(-0.82, 100.41);
  }
}

AdminMonitoringStation _savedStation() => const AdminMonitoringStation(
  id: 'station-data-uji',
  name: 'Pos DATA UJI',
  area: 'Kota Padang',
  streetName: 'Alamat lama DATA UJI',
  stationType: 'awlr',
  latitude: -0.95,
  longitude: 100.36,
  sourceName: 'Sumber pos DATA UJI',
  waterLevelReference: 'Patok lama DATA UJI',
  waterLevelReferenceSource: 'Dokumen DATA UJI',
  waterLevelReferenceVerifiedAt: null,
  thresholdSourceName: 'Dokumen ambang DATA UJI',
  measurementStaleAfterMinutes: 90,
  status: null,
  thresholdsCm: {'waspada': 100, 'siaga': 200, 'bahaya': 300},
  waterLevel: null,
  rainfall: null,
  waterLevelHistory: [],
  rainfallHistory: [],
);

const _token =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
http.Response _loginResponse() => http.Response(
  jsonEncode({
    'success': true,
    'access_token': _token,
    'admin': {
      'id': 1,
      'email': 'admin@example.test',
      'display_name': 'Admin DATA UJI',
    },
  }),
  200,
);

Future<AdminAuthClient> _client(
  Future<http.Response> Function(http.Request) handler,
) async {
  final client = AdminAuthClient(
    client: MockClient(handler),
    baseUrl: 'http://127.0.0.1:8000',
  );
  await client.login(
    email: 'admin@example.test',
    password: 'DATA-UJI-password',
  );
  return client;
}

Future<void> _pumpForm(
  WidgetTester tester, {
  required AdminAuthClient client,
  _LocationProvider? locationProvider,
  AdminMonitoringStation? station,
  VoidCallback? onSessionExpired,
}) async {
  tester.view.physicalSize = const Size(1000, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: AdminStationFormScreen(
        client: client,
        onSessionExpired: onSessionExpired ?? () {},
        station: station,
        locationProvider: locationProvider ?? _LocationProvider(),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 300));
}

void _tapMapCenter(WidgetTester tester) {
  const key = Key('station-location-map');
  final map = tester.widget<FlutterMap>(find.byKey(key));
  final offset = tester.getCenter(find.byKey(key));
  map.options.onTap!(TapPosition(offset, offset), const LatLng(-0.7, 100.35));
}

void main() {
  testWidgets(
    'create searches, selects a result, accepts address and saves the pin',
    (tester) async {
      Map<String, dynamic>? saved;
      final client = await _client((request) async {
        if (request.url.path.endsWith('/login.php')) return _loginResponse();
        if (request.url.path.endsWith('/evacuation-geocoding.php')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          if (body['operation'] == 'reverse') {
            return http.Response(
              jsonEncode({
                'success': true,
                'address': 'Alamat saran dari OpenStreetMap untuk DATA UJI',
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'results': [
                {
                  'name': 'Nama tempat dari geocoder',
                  'display_name': 'Nama tempat, Padang, Sumatera Barat',
                  'latitude': -0.8123456,
                  'longitude': 100.4234567,
                },
              ],
            }),
            200,
          );
        }
        expect(request.url.path, '/api/admin/stations.php');
        saved = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'success': true,
            'station': {'id': 'station-baru'},
          }),
          201,
        );
      });
      await _pumpForm(tester, client: client);
      await tester.enterText(
        find.byKey(const Key('station-name')),
        'Nama pos diverifikasi admin',
      );
      await tester.enterText(
        find.byKey(const Key('station-area')),
        'Kota Padang',
      );
      final query = find.byKey(const Key('station-place-query'));
      await tester.enterText(query, 'Balai Kota Padang');
      await tester.tap(find.byKey(const Key('station-place-search')));
      await tester.pumpAndSettle();
      expect(find.text('Nama tempat dari geocoder'), findsOneWidget);
      await tester.tap(find.text('Nama tempat dari geocoder'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.text('Titik terpilih: -0.812346, 100.423457'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('station-name')))
            .controller!
            .text,
        'Nama pos diverifikasi admin',
      );
      await tester.tap(find.byKey(const Key('station-use-suggested-address')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('station-save')));
      await tester.pumpAndSettle();
      expect(saved?['name'], 'Nama pos diverifikasi admin');
      expect(
        saved?['street_name'],
        'Alamat saran dari OpenStreetMap untuk DATA UJI',
      );
      expect(saved?['latitude'], closeTo(-0.8123456, 0.0000001));
      expect(saved?['longitude'], closeTo(100.4234567, 0.0000001));
    },
  );

  testWidgets(
    'edit denial preserves pin; selecting a new point saves only coordinates and address',
    (tester) async {
      Map<String, dynamic>? saved;
      final client = await _client((request) async {
        if (request.url.path.endsWith('/login.php')) return _loginResponse();
        if (request.url.path.endsWith('/evacuation-geocoding.php')) {
          return http.Response(
            jsonEncode({'success': false, 'message': 'offline'}),
            502,
          );
        }
        expect(request.url.path, '/api/admin/stations/update.php');
        saved = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(jsonEncode({'success': true}), 200);
      });
      final location = _LocationProvider()..denied = true;
      await _pumpForm(
        tester,
        client: client,
        station: _savedStation(),
        locationProvider: location,
      );
      expect(
        find.text('Titik terpilih: -0.950000, 100.360000'),
        findsOneWidget,
      );
      final useLocation = find.byKey(const Key('station-use-current-location'));
      await tester.tap(useLocation);
      await tester.pumpAndSettle();
      expect(location.calls, 0);
      await tester.tap(find.text('Ganti titik'));
      await tester.pumpAndSettle();
      expect(location.calls, 1);
      expect(
        find.text('Titik terpilih: -0.950000, 100.360000'),
        findsOneWidget,
      );
      expect(find.text('Izin lokasi perangkat ditolak.'), findsOneWidget);

      await tester.drag(
        find.byKey(const Key('station-location-map-pin')),
        const Offset(20, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('Titik terpilih: -0.950000, 100.360000'), findsNothing);
      final query = find.byKey(const Key('station-place-query'));
      await tester.enterText(query, 'Pasar DATA UJI');
      await tester.tap(find.byKey(const Key('station-place-search')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Pencarian gagal'), findsOneWidget);
      expect(
        tester.widget<TextField>(query).controller!.text,
        'Pasar DATA UJI',
      );

      await tester.enterText(
        find.byKey(const Key('station-street')),
        'Alamat manual admin DATA UJI',
      );
      _tapMapCenter(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.textContaining('Alamat otomatis tidak tersedia'),
        findsOneWidget,
      );
      expect(
        find.text('Titik terpilih: -0.700000, 100.350000'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('station-save')));
      await tester.pumpAndSettle();
      expect(saved?['id'], 'station-data-uji');
      expect(saved?['street_name'], 'Alamat manual admin DATA UJI');
      expect(saved?['latitude'], isNot(-0.95));
      expect(saved?['longitude'], isNot(100.36));
      expect(saved!.containsKey('water_level_reference'), isFalse);
      expect(saved!.containsKey('water_level_reference_source'), isFalse);
      expect(saved!.containsKey('threshold_source_name'), isFalse);
      expect(saved!.containsKey('threshold_waspada_cm'), isFalse);
      expect(saved!.containsKey('threshold_siaga_cm'), isFalse);
      expect(saved!.containsKey('threshold_bahaya_cm'), isFalse);
      expect(saved?['measurement_stale_after_minutes'], 90);
    },
  );

  testWidgets(
    'turning thresholds off preserves them unless deletion is explicit',
    (tester) async {
      final payloads = <Map<String, dynamic>>[];
      final client = await _client((request) async {
        if (request.url.path.endsWith('/login.php')) return _loginResponse();
        if (request.url.path.endsWith('/evacuation-geocoding.php')) {
          return http.Response(
            jsonEncode({'success': false, 'message': 'offline'}),
            502,
          );
        }
        payloads.add(jsonDecode(request.body) as Map<String, dynamic>);
        if (payloads.length == 1) {
          return http.Response(
            jsonEncode({'success': false, 'message': 'Penolakan DATA UJI'}),
            422,
          );
        }
        return http.Response(jsonEncode({'success': true}), 200);
      });
      await _pumpForm(tester, client: client, station: _savedStation());
      await tester.enterText(
        find.byKey(const Key('station-street')),
        'Alamat pos legacy setelah edit',
      );
      _tapMapCenter(tester);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byKey(const Key('station-threshold-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('station-threshold-delete')), findsOneWidget);
      await tester.tap(find.byKey(const Key('station-save')));
      await tester.pumpAndSettle();
      expect(payloads.single.containsKey('threshold_waspada_cm'), isFalse);
      expect(payloads.single.containsKey('threshold_source_name'), isFalse);
      expect(payloads.first['street_name'], 'Alamat pos legacy setelah edit');
      expect(payloads.first['latitude'], closeTo(-0.7, 0.0000001));
      expect(payloads.first['longitude'], closeTo(100.35, 0.0000001));
      expect(
        tester
            .widget<TextFormField>(find.byKey(const Key('station-street')))
            .controller!
            .text,
        'Alamat pos legacy setelah edit',
      );

      await tester.tap(find.byKey(const Key('station-threshold-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('station-save')));
      await tester.pumpAndSettle();
      expect(payloads.last['threshold_waspada_cm'], isNull);
      expect(payloads.last['threshold_siaga_cm'], isNull);
      expect(payloads.last['threshold_bahaya_cm'], isNull);
      expect(payloads.last['threshold_source_name'], isNull);
    },
  );

  testWidgets(
    'geocoding provider rate limit is distinct from empty search results',
    (tester) async {
      final client = await _client((request) async {
        if (request.url.path.endsWith('/login.php')) return _loginResponse();
        return http.Response(
          jsonEncode({
            'success': false,
            'code': 'provider_rate_limited',
            'message': 'Layanan geocoding sedang membatasi permintaan.',
          }),
          429,
        );
      });
      await _pumpForm(tester, client: client, station: _savedStation());
      await tester.enterText(
        find.byKey(const Key('station-place-query')),
        'jati',
      );
      await tester.tap(find.byKey(const Key('station-place-search')));
      await tester.pumpAndSettle();
      expect(find.textContaining('membatasi permintaan'), findsOneWidget);
      expect(find.textContaining('Tidak ada hasil'), findsNothing);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('station-place-query')))
            .controller!
            .text,
        'jati',
      );
    },
  );

  testWidgets('expired admin session is reported separately', (tester) async {
    var sessionExpired = false;
    final client = await _client((request) async {
      if (request.url.path.endsWith('/login.php')) return _loginResponse();
      return http.Response(
        jsonEncode({
          'success': false,
          'message': 'Autentikasi admin diperlukan.',
        }),
        401,
      );
    });
    await _pumpForm(
      tester,
      client: client,
      station: _savedStation(),
      onSessionExpired: () => sessionExpired = true,
    );
    await tester.enterText(
      find.byKey(const Key('station-place-query')),
      'jati',
    );
    await tester.tap(find.byKey(const Key('station-place-search')));
    await tester.pumpAndSettle();
    expect(sessionExpired, isTrue);
    expect(find.textContaining('Sesi admin berakhir'), findsOneWidget);
  });

  testWidgets(
    'new form does not treat the default map center as a selected point',
    (tester) async {
      var createCalls = 0;
      final client = await _client((request) async {
        if (request.url.path.endsWith('/login.php')) return _loginResponse();
        createCalls++;
        return http.Response(
          jsonEncode({
            'success': true,
            'station': {'id': 'unexpected'},
          }),
          201,
        );
      });
      await _pumpForm(tester, client: client);
      await tester.enterText(
        find.byKey(const Key('station-name')),
        'Nama DATA UJI',
      );
      await tester.enterText(
        find.byKey(const Key('station-area')),
        'Kabupaten DATA UJI',
      );
      await tester.tap(find.byKey(const Key('station-save')));
      await tester.pumpAndSettle();
      expect(createCalls, 0);
      expect(
        find.textContaining('Pilih titik pos pada peta.'),
        findsAtLeastNWidgets(1),
      );
    },
  );
}
