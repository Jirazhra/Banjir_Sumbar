import 'dart:convert';

import 'package:banjir_sumbar/screens/detail_pos_screen.dart';
import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _station({
  required String id,
  required String name,
  required String area,
  required double? rainfall,
  required DateTime measuredAt,
  List<Map<String, Object?>> history = const [],
}) => {
  'id': id,
  'name': name,
  'area': area,
  'station_type': 'arr',
  'latitude': -0.9,
  'longitude': 100.3,
  'source_name': 'Sensor operasional',
  'thresholds_cm': null,
  'status': null,
  'latest_water_level': null,
  'latest_rainfall': rainfall == null
      ? null
      : {
          'value_mm': rainfall,
          'measured_at': measuredAt.toIso8601String(),
          'period_start': measuredAt
              .subtract(const Duration(hours: 1))
              .toIso8601String(),
          'period_end': measuredAt.toIso8601String(),
          'source_name': 'Sensor operasional',
          'data_classification': 'operational',
        },
  'water_level_history_24h': [],
  'rainfall_history_24h': history,
};

void main() {
  testWidgets(
    'menampilkan sensor hujan, filter periode/wilayah, riwayat dan detail dengan ID server',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now().toUtc();
      final heavy = _station(
        id: 'rain-77',
        name: 'Pos Hujan Arau',
        area: 'Kota Padang',
        rainfall: 22,
        measuredAt: now,
        history: [
          {
            'value_mm': 4,
            'measured_at': now
                .subtract(const Duration(hours: 2))
                .toIso8601String(),
            'period_start': now
                .subtract(const Duration(hours: 3))
                .toIso8601String(),
            'period_end': now
                .subtract(const Duration(hours: 2))
                .toIso8601String(),
          },
          {
            'value_mm': 22,
            'measured_at': now.toIso8601String(),
            'period_start': now
                .subtract(const Duration(hours: 1))
                .toIso8601String(),
            'period_end': now.toIso8601String(),
          },
        ],
      );
      final light = _station(
        id: 'rain-88',
        name: 'Pos Hujan Anai',
        area: 'Kabupaten Padang Pariaman',
        rainfall: 6,
        measuredAt: now,
      );
      final noMeasurement = _station(
        id: 'rain-empty',
        name: 'Pos Tanpa Data',
        area: 'Kota Padang',
        rainfall: null,
        measuredAt: now,
      );
      final requests = <http.Request>[];
      final client = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/stations.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'stations': [heavy, light, noMeasurement],
            }),
            200,
          );
        }
        if (request.url.path == '/api/stations/detail.php') {
          return http.Response(
            jsonEncode({'success': true, 'station': heavy}),
            200,
          );
        }
        return http.Response('{"success":true,"stations":[]}', 200);
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: CurahHujanWebScreen(
            monitoringStationApiClient: MonitoringStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('rainfall-web-sidebar-header')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('rainfall-web-footer')), findsOneWidget);
      expect(find.byKey(const Key('rainfall-web-row-rain-77')), findsOneWidget);
      expect(find.byKey(const Key('rainfall-web-row-rain-88')), findsOneWidget);
      expect(
        find.byKey(const Key('rainfall-web-row-rain-empty')),
        findsNothing,
      );
      expect(find.text('22 mm'), findsOneWidget);
      expect(find.text('6 mm'), findsOneWidget);
      expect(find.text('≥15 mm per pengukuran'), findsWidgets);
      expect(find.textContaining('WIB–'), findsWidgets);
      expect(find.text('Ekstrem'), findsNothing);
      expect(find.text('Semua pengukuran'), findsOneWidget);
      expect(
        find.byKey(const Key('rainfall-web-history-chart')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('rainfall-web-area-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kabupaten Padang Pariaman').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rainfall-web-row-rain-88')), findsOneWidget);
      expect(find.byKey(const Key('rainfall-web-row-rain-77')), findsNothing);
      await tester.tap(find.byKey(const Key('rainfall-web-area-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semua kota').last);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rainfall-web-period-filter')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('rainfall-web-period-filter')),
          matching: find.text('≥15 mm per pengukuran'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rainfall-web-row-rain-77')), findsOneWidget);
      expect(find.byKey(const Key('rainfall-web-row-rain-88')), findsNothing);
      await tester.tap(find.byKey(const Key('rainfall-web-detail-rain-77')));
      await tester.pumpAndSettle();
      expect(find.byType(LiveDetailPosScreen), findsOneWidget);
      expect(
        tester
            .widget<LiveDetailPosScreen>(find.byType(LiveDetailPosScreen))
            .stationId,
        'rain-77',
      );
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/stations/detail.php' &&
              request.url.queryParameters['id'] == 'rain-77',
        ),
        isTrue,
      );
    },
  );

  testWidgets('navigasi dari Beranda Web membuka Curah Hujan Web', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = MockClient(
      (_) async => http.Response('{"success":true,"stations":[]}', 200),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomeWebScreen(
          newsApiClient: NewsApiClient(client: client),
          alertApiClient: AlertApiClient(client: client),
          weatherApiClient: WeatherApiClient(client: client),
          monitoringStationApiClient: MonitoringStationApiClient(
            client: client,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-web-nav-Curah Hujan')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rainfall-web-screen')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('kegagalan sumber menampilkan retry lalu memuat data', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var attempts = 0;
    final now = DateTime.now().toUtc();
    final row = _station(
      id: 'rain-retry',
      name: 'Pos Retry',
      area: 'Kota Padang',
      rainfall: 3,
      measuredAt: now,
    );
    final client = MockClient((request) async {
      if (request.url.path != '/api/stations.php') {
        return http.Response('{}', 404);
      }
      attempts++;
      if (attempts == 1) {
        return http.Response(
          '{"success":false,"message":"Server pengukuran belum merespons."}',
          503,
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'stations': [row],
        }),
        200,
      );
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: CurahHujanWebScreen(
          monitoringStationApiClient: MonitoringStationApiClient(
            client: client,
            baseUrl: 'http://127.0.0.1:8001',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Server pengukuran belum merespons.'), findsOneWidget);
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('rainfall-web-row-rain-retry')),
      findsOneWidget,
    );
    expect(attempts, 2);
  });

  testWidgets(
    'layar sempit menaruh footer setelah daftar yang dapat di-scroll',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final now = DateTime.now().toUtc();
      final client = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'stations': [
              _station(
                id: 'rain-mobile',
                name: 'Pos Hujan Mobile',
                area: 'Kota Padang',
                rainfall: 2,
                measuredAt: now,
              ),
            ],
          }),
          200,
        ),
      );
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          home: CurahHujanWebScreen(
            monitoringStationApiClient: MonitoringStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scroll = find.byKey(const Key('rainfall-web-scroll'));
      final footer = find.byKey(const Key('rainfall-web-footer'));
      expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
      await tester.ensureVisible(
        find.byKey(const Key('rainfall-web-footer-contacts')),
      );
      await tester.pumpAndSettle();
      final rect = tester.getRect(
        find.byKey(const Key('rainfall-web-footer-contacts')),
      );
      expect(rect.top, greaterThanOrEqualTo(0));
      expect(rect.bottom, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    },
  );
}
