import 'dart:convert';

import 'package:banjir_sumbar/screens/curah_hujan_screen.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _station({
  required String id,
  required String name,
  String area = 'Kota Padang',
  String type = 'arr',
  String? street = 'Jalan DATA UJI',
  Object? rainfall = const {
    'value_mm': 12.5,
    'measured_at': '2026-10-26T10:00:00+07:00',
  },
}) => {
  'id': id,
  'name': name,
  'area': area,
  'street_name': street,
  'station_type': type,
  'latitude': -0.9,
  'longitude': 100.4,
  'source_name': 'DATA UJI',
  'thresholds_cm': null,
  'status': null,
  'latest_water_level': null,
  'latest_rainfall': rainfall,
  'water_level_history_24h': <Object>[],
  'rainfall_history_24h': rainfall == null
      ? <Object>[]
      : [
          {'value_mm': 8, 'measured_at': '2026-10-26T09:00:00+07:00'},
          rainfall,
        ],
};

Future<void> _pumpScreen(
  WidgetTester tester,
  MonitoringStationApiClient api,
) async {
  await tester.pumpWidget(MaterialApp(home: CurahHujanScreen(apiClient: api)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'loads ARR and combined readings and opens rainfall detail by server ID',
    (tester) async {
      final requests = <http.Request>[];
      final rows = [
        _station(id: 'station-arr', name: 'Pos ARR DATA UJI'),
        _station(
          id: 'station-combined',
          name: 'Pos Gabungan DATA UJI',
          type: 'awlr_arr',
          area: 'Kota Pariaman',
          street: null,
        ),
        _station(
          id: 'station-awlr',
          name: 'Pos AWLR',
          type: 'awlr',
          rainfall: null,
        ),
        _station(
          id: 'station-cctv',
          name: 'Pos CCTV',
          type: 'cctv',
          rainfall: null,
        ),
      ];
      final mock = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/stations.php') {
          return http.Response(
            jsonEncode({'success': true, 'stations': rows}),
            200,
          );
        }
        expect(request.url.path, '/api/stations/detail.php');
        return http.Response(
          jsonEncode({'success': true, 'station': rows[1]}),
          200,
        );
      });
      addTearDown(mock.close);

      await _pumpScreen(tester, MonitoringStationApiClient(client: mock));

      expect(
        find.byKey(const Key('rainfall-card-station-arr')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('rainfall-card-station-combined')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('rainfall-card-station-awlr')), findsNothing);
      expect(find.byKey(const Key('rainfall-card-station-cctv')), findsNothing);
      expect(find.text('Pos ARR DATA UJI'), findsOneWidget);
      expect(
        find.textContaining('Kota Padang, Jalan DATA UJI'),
        findsOneWidget,
      );
      expect(find.textContaining('26/10/2026 10:00 WIB'), findsNWidgets(2));
      expect(find.text('12.5 mm'), findsNWidgets(2));
      expect(
        find.text('Pengamatan curah hujan (mm) • Sumatra Barat'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Periode akumulasi belum ditentukan'),
        findsOneWidget,
      );

      await tester.tap(find.text('ARR'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('rainfall-card-station-arr')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('rainfall-card-station-combined')),
        findsNothing,
      );
      await tester.tap(find.text('Gabungan'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('rainfall-card-station-combined')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('rainfall-card-station-arr')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('rainfall-search')),
        'Pariaman',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('rainfall-card-station-combined')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const Key('rainfall-station-station-combined')),
      );
      await tester.pumpAndSettle();
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/stations/detail.php' &&
              request.url.queryParameters['id'] == 'station-combined',
        ),
        isTrue,
      );
      expect(find.byKey(const Key('live-rainfall-chart')), findsOneWidget);
      expect(
        find.text('Riwayat pengamatan yang tersedia (24 jam)'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Periode pengamatan belum ditentukan.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'shows no measurement without substituting 0 mm or adding location',
    (tester) async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'stations': [
              _station(
                id: 'station-empty',
                name: 'Pos tanpa pengukuran',
                area: 'Kabupaten Agam',
                street: null,
                rainfall: null,
              ),
            ],
          }),
          200,
        ),
      );
      addTearDown(mock.close);

      await _pumpScreen(tester, MonitoringStationApiClient(client: mock));

      expect(find.text('Belum ada pengukuran'), findsOneWidget);
      expect(
        find.textContaining('Waktu pengukuran belum tersedia'),
        findsOneWidget,
      );
      expect(find.text('0 mm'), findsNothing);
      expect(
        find.textContaining('Kabupaten Agam • Waktu pengukuran belum tersedia'),
        findsOneWidget,
      );
      expect(find.textContaining('Jalan'), findsNothing);
    },
  );

  testWidgets(
    'shows retry after API error and empty state when no rainfall stations exist',
    (tester) async {
      var calls = 0;
      final mock = MockClient((_) async {
        calls++;
        if (calls == 1) {
          return http.Response(
            jsonEncode({
              'success': false,
              'message': 'Server DATA UJI tidak tersedia.',
            }),
            500,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'stations': <Object>[]}),
          200,
        );
      });
      addTearDown(mock.close);

      await _pumpScreen(tester, MonitoringStationApiClient(client: mock));
      expect(find.text('Server DATA UJI tidak tersedia.'), findsOneWidget);
      expect(find.byKey(const Key('rainfall-retry')), findsOneWidget);

      await tester.tap(find.byKey(const Key('rainfall-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rainfall-empty-state')), findsOneWidget);
      expect(find.byKey(const Key('rainfall-empty-refresh')), findsOneWidget);
    },
  );
}
