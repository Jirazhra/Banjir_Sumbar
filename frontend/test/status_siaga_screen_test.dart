import 'dart:convert';

import 'package:banjir_sumbar/screens/status_siaga_screen.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _station({
  required String id,
  required String name,
  String area = 'Kota Padang',
  String type = 'awlr',
  String? street = 'Jalan DATA UJI',
  String? status = 'waspada',
  Object? water = const {
    'value_cm': 123.5,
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
  'status': status,
  'latest_water_level': water,
  'latest_rainfall': null,
  'water_level_history_24h': water == null
      ? <Object>[]
      : [
          {'value_cm': 100, 'measured_at': '2026-10-26T09:00:00+07:00'},
          water,
        ],
  'rainfall_history_24h': <Object>[],
};

Future<void> _pumpScreen(
  WidgetTester tester,
  MonitoringStationApiClient api,
) async {
  await tester.pumpWidget(MaterialApp(home: StatusSiagaScreen(apiClient: api)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('uses server AWLR data, filters and opens detail by server ID', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final rows = [
      _station(id: 'station-awlr', name: 'Pos DATA UJI', street: null),
      _station(
        id: 'station-combined',
        name: 'Pos Gabungan DATA UJI',
        type: 'awlr_arr',
        area: 'Kota Pariaman',
        status: 'bahaya',
      ),
      _station(id: 'station-arr', name: 'Pos ARR', type: 'arr'),
      _station(
        id: 'station-cctv',
        name: 'Pos CCTV',
        type: 'cctv',
        water: null,
        status: null,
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

    expect(find.byKey(const Key('status-loading')), findsNothing);
    expect(find.byKey(const Key('status-card-station-awlr')), findsOneWidget);
    expect(
      find.byKey(const Key('status-card-station-combined')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('status-card-station-arr')), findsNothing);
    expect(find.byKey(const Key('status-card-station-cctv')), findsNothing);
    expect(find.text('123.5 cm'), findsNWidgets(2));
    expect(find.text('Kota Padang • 26/10/2026 10:00 WIB'), findsOneWidget);
    expect(find.text('Waspada'), findsOneWidget);
    expect(find.text('Bahaya'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('warning-search')), 'Pariaman');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('status-card-station-awlr')), findsNothing);
    expect(
      find.byKey(const Key('status-card-station-combined')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('status-station-station-combined')));
    await tester.pumpAndSettle();
    expect(
      requests.any(
        (request) =>
            request.url.path == '/api/stations/detail.php' &&
            request.url.queryParameters['id'] == 'station-combined',
      ),
      isTrue,
    );
    expect(find.byKey(const Key('live-station-source-banner')), findsOneWidget);
  });

  testWidgets(
    'does not invent measurement or Normal status when API fields are null',
    (tester) async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'stations': [
              _station(
                id: 'station-no-reading',
                name: 'Pos tanpa pengukuran',
                area: 'Kabupaten Agam',
                street: null,
                status: null,
                water: null,
              ),
            ],
          }),
          200,
        ),
      );
      addTearDown(mock.close);

      await _pumpScreen(tester, MonitoringStationApiClient(client: mock));

      expect(find.text('Status belum tersedia'), findsOneWidget);
      expect(find.text('Belum tersedia'), findsOneWidget);
      expect(
        find.textContaining('Waktu pengukuran belum tersedia'),
        findsOneWidget,
      );
      expect(find.textContaining('cm'), findsNothing);
      expect(find.text('Normal'), findsNothing);
      expect(
        find.text('Kabupaten Agam • Waktu pengukuran belum tersedia'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'shows server errors with retry and successful empty list state',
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
      expect(find.byKey(const Key('warning-retry')), findsOneWidget);

      await tester.tap(find.byKey(const Key('warning-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('warning-empty-state')), findsOneWidget);
      expect(find.byKey(const Key('warning-empty-refresh')), findsOneWidget);
    },
  );
}
