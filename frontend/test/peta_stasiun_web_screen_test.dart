import 'dart:convert';

import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/screens/detail_pos_screen.dart';
import 'package:banjir_sumbar/screens/sitaba_detail_pos_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/sitaba_station_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final sitabaPayload = {
    'success': true,
    'source': 'SITABA',
    'manager': 'BWS SUMATERA V',
    'fetched_at': '2026-11-02T08:00:00Z',
    'cache_stale': false,
    'stations': [
      {
        'id': 'pos-asli-42',
        'name': 'Pos Uji Air',
        'manager': 'BWS SUMATERA V',
        'longitude': 100.36,
        'latitude': -0.95,
        'water_level': 1.37,
        'status': 'Normal',
        'measured_at': '2026-11-02T07:30:00Z',
        'source_retrieved_at': '2026-11-02T08:00:00Z',
        'measurement_stale': false,
      },
    ],
  };

  final arrStation = <String, Object?>{
    'id': 'arr-server-77',
    'name': 'Pos Hujan Sumber',
    'area': 'Kabupaten Uji',
    'station_type': 'arr',
    'latitude': -0.82,
    'longitude': 100.41,
    'source_name': 'Sumber resmi',
    'thresholds_cm': null,
    'status': null,
    'latest_water_level': null,
    'latest_rainfall': {
      'value_mm': 12,
      'measured_at': '2026-11-02T07:30:00+07:00',
    },
    'water_level_history_24h': [],
    'rainfall_history_24h': [],
  };

  testWidgets(
    'filter ARR memakai koordinat dan detail dari ID pos monitoring',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final detailIds = <String>[];
      final client = MockClient((request) async {
        if (request.url.path == '/api/sitaba-water-level.php') {
          return http.Response(jsonEncode(sitabaPayload), 200);
        }
        if (request.url.path == '/api/stations.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'stations': [arrStation],
            }),
            200,
          );
        }
        if (request.url.path == '/api/stations/detail.php') {
          final id = request.url.queryParameters['id']!;
          detailIds.add(id);
          return http.Response(
            jsonEncode({'success': true, 'station': arrStation}),
            200,
          );
        }
        return http.Response('{}', 404);
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: PetaStasiunWebScreen(
            sitabaStationApiClient: SitabaStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
            monitoringStationApiClient: MonitoringStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('station-map-web-filter-arr')));
      await tester.pumpAndSettle();

      final map = tester.widget<FlutterMap>(
        find.byKey(const Key('station-map-web-view')),
      );
      final marker = map.children
          .whereType<MarkerLayer>()
          .single
          .markers
          .single;
      expect(marker.point.latitude, -0.82);
      expect(marker.point.longitude, 100.41);
      await tester.tap(
        find.byKey(
          const Key('station-map-web-marker-monitoring-arr-server-77'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('12.0 mm'), findsOneWidget);
      await tester.tap(find.byKey(const Key('station-map-web-detail')));
      await tester.pumpAndSettle();
      expect(find.byType(LiveDetailPosScreen), findsOneWidget);
      expect(
        tester
            .widget<LiveDetailPosScreen>(find.byType(LiveDetailPosScreen))
            .stationId,
        'arr-server-77',
      );
      expect(detailIds, ['arr-server-77']);

      await tester.tap(find.byKey(const Key('live-station-detail-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('station-map-web-filter-cctv')));
      await tester.pumpAndSettle();
      expect(find.text('CCTV belum tersedia'), findsOneWidget);
      expect(
        tester
            .widget<FlutterMap>(find.byKey(const Key('station-map-web-view')))
            .children
            .whereType<MarkerLayer>()
            .single
            .markers,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Web memakai koordinat sumber, marker dapat dipilih dan detail mempertahankan ID',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final client = MockClient((request) async {
        if (request.url.path == '/api/sitaba-water-level.php') {
          return http.Response(jsonEncode(sitabaPayload), 200);
        }
        return http.Response('{"success":true,"stations":[]}', 200);
      });
      addTearDown(client.close);

      await tester.pumpWidget(
        MaterialApp(
          home: PetaStasiunWebScreen(
            sitabaStationApiClient: SitabaStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
            monitoringStationApiClient: MonitoringStationApiClient(
              client: client,
              baseUrl: 'http://127.0.0.1:8001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('station-map-web-screen')), findsOneWidget);
      expect(
        find.byKey(const Key('station-map-web-sidebar-header')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('station-map-web-nav-Peta Stasiun')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('station-map-web-footer')), findsOneWidget);
      final map = tester.widget<FlutterMap>(
        find.byKey(const Key('station-map-web-view')),
      );
      final markers = map.children.whereType<MarkerLayer>().single.markers;
      expect(markers.single.point.latitude, -0.95);
      expect(markers.single.point.longitude, 100.36);
      await tester.tap(
        find.byKey(const Key('station-map-web-marker-sitaba-pos-asli-42')),
      );
      await tester.pumpAndSettle();
      expect(find.text('1.37 m'), findsOneWidget);
      await tester.tap(find.byKey(const Key('station-map-web-detail')));
      await tester.pumpAndSettle();
      expect(find.byType(SitabaDetailPosScreen), findsOneWidget);
      expect(
        tester
            .widget<SitabaDetailPosScreen>(find.byType(SitabaDetailPosScreen))
            .station
            .id,
        'pos-asli-42',
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('sidebar Beranda Web membuka Peta Stasiun Web', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = MockClient((request) async {
      if (request.url.path == '/api/sitaba-water-level.php') {
        return http.Response(jsonEncode(sitabaPayload), 200);
      }
      return http.Response('{"success":true,"stations":[]}', 200);
    });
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
          sitabaStationApiClient: SitabaStationApiClient(client: client),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-web-nav-Peta Stasiun')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('station-map-web-screen')), findsOneWidget);
    expect(
      find.byKey(const Key('station-map-web-nav-Peta Stasiun')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('layar sempit menyediakan footer setelah konten peta', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final client = MockClient(
      (_) async => http.Response(jsonEncode(sitabaPayload), 200),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: PetaStasiunWebScreen(
          sitabaStationApiClient: SitabaStationApiClient(
            client: client,
            baseUrl: 'http://127.0.0.1:8001',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final scroll = find.byKey(const Key('station-map-web-scroll'));
    final footer = find.byKey(const Key('station-map-web-footer'));
    expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
    await tester.ensureVisible(
      find.byKey(const Key('station-map-web-footer-contacts')),
    );
    await tester.pumpAndSettle();
    final footerButton = tester.getRect(
      find.byKey(const Key('station-map-web-footer-contacts')),
    );
    expect(footerButton.top, greaterThanOrEqualTo(0));
    expect(footerButton.bottom, lessThanOrEqualTo(844));
    expect(tester.takeException(), isNull);
  });
}
