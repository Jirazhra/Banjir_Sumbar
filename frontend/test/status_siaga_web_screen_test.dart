import 'dart:convert';

import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/services/sitaba_station_api_client.dart';
import 'package:banjir_sumbar/screens/sitaba_detail_pos_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final goodPayload = {
    'success': true,
    'source': 'SITABA',
    'manager': 'BWS SUMATERA V',
    'fetched_at': '2026-11-02T08:00:00Z',
    'cache_stale': false,
    'stations': [
      {
        'id': 'server-pos-42',
        'name': 'Pos Duga Air Sungai Batang Arau',
        'manager': 'BWS SUMATERA V',
        'longitude': 100.36,
        'latitude': -0.95,
        'water_level': 1.37,
        'status': null,
        'measured_at': null,
        'source_retrieved_at': null,
        'measurement_stale': false,
      },
      {
        'id': 'server-pos-17',
        'name': 'Pos Duga Air Sungai Kuranji',
        'manager': 'BWS SUMATERA V',
        'longitude': 100.42,
        'latitude': -0.90,
        'water_level': 2.1,
        'status': 'Siaga 3',
        'measured_at': '2026-11-02T07:30:00Z',
        'source_retrieved_at': '2026-11-02T08:00:00Z',
        'measurement_stale': false,
      },
    ],
  };

  http.Response response(Map<String, Object?> payload) =>
      http.Response(jsonEncode(payload), 200);

  Future<void> showWeb(
    WidgetTester tester, {
    required Size size,
    required http.Client client,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: StatusSiagaWebScreen(
          sitabaClient: SitabaStationApiClient(
            client: client,
            baseUrl: 'http://127.0.0.1:8001',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('desktop memakai sidebar bersama dan data SITABA asli', (
    tester,
  ) async {
    await showWeb(
      tester,
      size: const Size(1440, 1000),
      client: MockClient((_) async => response(goodPayload)),
    );

    expect(find.byKey(const Key('status-siaga-web-screen')), findsOneWidget);
    expect(find.byKey(const Key('status-web-sidebar-header')), findsOneWidget);
    expect(
      find.byKey(const Key('status-web-nav-Status Siaga')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('status-web-footer')), findsOneWidget);
    expect(find.text('Pos Air Sungai Batang Arau'), findsWidgets);
    expect(find.text('Status belum tersedia'), findsWidgets);
    expect(find.text('Normal'), findsNothing);
    expect(find.text('Wilayah belum terverifikasi'), findsWidgets);
  });

  testWidgets('detail pos meneruskan data dan identitas pos server', (
    tester,
  ) async {
    await showWeb(
      tester,
      size: const Size(1440, 1000),
      client: MockClient((_) async => response(goodPayload)),
    );

    await tester.tap(find.byKey(const Key('status-web-card-server-pos-42')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('status-web-open-detail')));
    await tester.pumpAndSettle();
    expect(find.byType(SitabaDetailPosScreen), findsOneWidget);
    expect(
      tester
          .widget<SitabaDetailPosScreen>(find.byType(SitabaDetailPosScreen))
          .station
          .id,
      'server-pos-42',
    );
  });

  testWidgets('layar sempit tetap menaruh footer di dalam konten scroll', (
    tester,
  ) async {
    await showWeb(
      tester,
      size: const Size(390, 844),
      client: MockClient((_) async => response(goodPayload)),
    );

    final scroll = find.byKey(const Key('status-web-scroll'));
    final footer = find.byKey(const Key('status-web-footer'));
    expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(
      find.byKey(const Key('status-web-footer-contacts')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .getRect(find.byKey(const Key('status-web-footer-contacts')))
          .bottom,
      lessThanOrEqualTo(844),
    );
  });

  testWidgets('kegagalan awal menampilkan coba lagi dan pemuatan ulang', (
    tester,
  ) async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      return requests == 1
          ? http.Response('{"success":false,"message":"offline"}', 503)
          : response(goodPayload);
    });
    await showWeb(tester, size: const Size(1440, 1000), client: client);
    expect(find.byKey(const Key('status-web-error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('status-web-retry')));
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(find.text('Pos Air Sungai Batang Arau'), findsWidgets);
  });
}
