import 'dart:convert';

import 'package:banjir_sumbar/models/sitaba_station.dart';
import 'package:banjir_sumbar/screens/status_siaga_screen.dart';
import 'package:banjir_sumbar/screens/sitaba_detail_pos_screen.dart';
import 'package:banjir_sumbar/services/sitaba_station_api_client.dart';
import 'package:banjir_sumbar/utils/sitaba_station_presentation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _posts = <(String, String, double, String, String)>[
  (
    'kuranji',
    'POS DUGA AIR BATANG KURANJI',
    1.14,
    'siaga 4',
    '2025-06-11T05:22:22+07:00',
  ),
  (
    'bungus',
    'POS DUGA AIR BATANG BUNGUS',
    0.22,
    'siaga 3',
    '2026-08-18T06:20:00+07:00',
  ),
  (
    'antokan',
    'POS DUGA AIR BATANG ANTOKAN',
    0.36,
    'siaga 2',
    '2026-08-18T06:20:00+07:00',
  ),
  (
    'bangko',
    'POS DUGA AIR BATANG BANGKO',
    0.54,
    'siaga 1',
    '2026-08-18T06:17:29+07:00',
  ),
  (
    'mangor',
    'POS DUGA AIR BATANG MANGOR',
    0.4,
    'siaga 4',
    '2025-09-25T10:41:03+07:00',
  ),
  (
    'anai',
    'POS DUGA AIR BATANG ANAI (BENDUNG ANAI)',
    0.61,
    'siaga 3',
    '2026-08-18T06:19:56+07:00',
  ),
];

Map<String, dynamic> _station((String, String, double, String, String) post) =>
    {
      'id': post.$1,
      'name': post.$2,
      'manager': 'BWS SUMATERA V',
      'longitude': 100.3925,
      'latitude': -0.92,
      'water_level': post.$3,
      'status': post.$4,
      'measured_at': post.$5,
      'source_retrieved_at': '2026-11-01T13:16:04+07:00',
      'measurement_stale': true,
      'status_color': '#1873F5',
    };

Map<String, dynamic> _response({
  List<Map<String, dynamic>>? stations,
  bool cacheStale = false,
}) => {
  'success': true,
  'source': 'SITABA',
  'manager': 'BWS SUMATERA V',
  'fetched_at': '2026-11-01T13:16:04+07:00',
  'cache_stale': cacheStale,
  'stations': stations ?? _posts.map(_station).toList(),
};

Future<void> _pumpScreen(
  WidgetTester tester,
  SitabaStationApiClient api,
) async {
  await tester.pumpWidget(
    MaterialApp(home: StatusSiagaScreen(sitabaClient: api)),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('formats names for display and retains the original SITABA name', () {
    final station = SitabaStation.fromJson(_station(_posts.first));
    expect(station.name, 'POS DUGA AIR BATANG KURANJI');
    expect(sitabaDisplayName(station.name), 'Pos Air Batang Kuranji');
    expect(
      sitabaDisplayName(_posts.last.$2),
      'Pos Air Batang Anai (Bendung Anai)',
    );
    expect(sitabaNameMatches(station, 'DUGA AIR BATANG KURANJI'), isTrue);
  });

  test('uses the Figma status colors without recalculating status', () {
    expect(sitabaStatusColor('siaga 1'), const Color(0xFF219653));
    expect(sitabaStatusColor('Siaga 2'), const Color(0xFFF2C94C));
    expect(sitabaStatusColor('siaga 3'), const Color(0xFFF2C94C));
    expect(sitabaStatusColor('siaga 4'), const Color(0xFFEB5757));
  });

  testWidgets('Status and Detail AppBars use Beranda height', (tester) async {
    final mock = MockClient(
      (_) async => http.Response(jsonEncode(_response()), 200),
    );
    addTearDown(mock.close);
    await _pumpScreen(tester, SitabaStationApiClient(client: mock));

    final statusAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(statusAppBar.toolbarHeight, isNull);
    expect(statusAppBar.preferredSize.height, kToolbarHeight);
    expect(tester.widget<Text>(find.text('Status Siaga')).style, isNull);
    expect(
      tester
          .widget<Icon>(
            find.descendant(
              of: find.byKey(const Key('warning-back')),
              matching: find.byType(Icon),
            ),
          )
          .size,
      isNull,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SitabaDetailPosScreen(
          station: SitabaStation.fromJson(_station(_posts.first)),
          cacheStale: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final detailAppBar = tester.widget<AppBar>(find.byType(AppBar));
    expect(detailAppBar.toolbarHeight, isNull);
    expect(
      tester.widget<Text>(find.byKey(const Key('sitaba-detail-title'))).style,
      isNull,
    );
    expect(
      detailAppBar.preferredSize.height,
      statusAppBar.preferredSize.height,
    );
  });
  testWidgets(
    'searches source names, opens each stable post detail, and preserves filter on return',
    (tester) async {
      final mock = MockClient(
        (_) async => http.Response(jsonEncode(_response()), 200),
      );
      addTearDown(mock.close);
      await _pumpScreen(tester, SitabaStationApiClient(client: mock));

      expect(find.text('Status Siaga'), findsOneWidget);
      expect(find.text('Sumber pos: SITABA'), findsOneWidget);
      expect(find.text('BWS SUMATERA V'), findsWidgets);
      expect(find.byKey(const Key('warning-navigation')), findsOneWidget);
      expect(find.byKey(const Key('warning-open-alerts')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 6',
      );

      await tester.enterText(find.byKey(const Key('warning-search')), 'DUGA');
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 6',
      );
      expect(find.text('POS DUGA AIR BATANG KURANJI'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('warning-search')),
        'POS DUGA AIR BATANG KURANJI',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 1',
      );
      expect(find.byKey(const Key('status-name-kuranji')), findsOneWidget);
      expect(find.text('Pos Air Batang Kuranji'), findsWidgets);
      expect(
        tester
            .widget<Text>(find.byKey(const Key('status-water-level-kuranji')))
            .data,
        '1.14',
      );
      expect(find.byKey(const Key('status-demo-kuranji')), findsOneWidget);
      expect(find.byKey(const Key('status-trend-kuranji')), findsOneWidget);
      expect(find.textContaining('1.14 m'), findsNothing);
      expect(find.textContaining('1.14 cm'), findsNothing);
      expect(
        tester
            .widget<Container>(find.byKey(const Key('status-label-kuranji')))
            .decoration,
        isA<BoxDecoration>().having(
          (decoration) => (decoration.gradient! as LinearGradient).colors.first,
          'Siaga 4 gradient base color',
          const Color(0xFFEB5757),
        ),
      );
      expect(find.text('Siaga 4'), findsOneWidget);
      expect(find.byKey(const Key('warning-refresh')), findsOneWidget);
      expect(find.byKey(const Key('status-stale-kuranji')), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('status-open-detail-kuranji')),
      );
      await tester.tap(find.byKey(const Key('status-open-detail-kuranji')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sitaba-detail-kuranji')), findsOneWidget);
      expect(find.byKey(const Key('sitaba-detail-title')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('sitaba-detail-level'))).data,
        '1.14',
      );
      expect(find.textContaining('1.14 cm'), findsNothing);
      expect(find.byKey(const Key('sitaba-detail-unit-note')), findsOneWidget);
      expect(find.byKey(const Key('sitaba-detail-demo-note')), findsOneWidget);
      expect(find.textContaining('SITABA · BWS SUMATERA V'), findsOneWidget);
      expect(
        find.text('Data lama — angka ini bukan kondisi terkini.'),
        findsOneWidget,
      );
      expect(find.text('11 Juni 2025 05:22 WIB'), findsOneWidget);
      expect(find.text('01 November 2026 13:16 WIB'), findsOneWidget);
      expect(find.byKey(const Key('sitaba-detail-tabs')), findsOneWidget);
      expect(
        find.byKey(const Key('sitaba-detail-graph-heading')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('sitaba-detail-chart-demo')),
        260,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('sitaba-detail-chart')), findsOneWidget);
      expect(
        find.text('Visualisasi akademik · bukan riwayat pengukuran aktual'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('sitaba-detail-threshold-demo')),
        240,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('Ambang contoh akademik · bukan ambang resmi SITABA'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('sitaba-detail-tab-1')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sitaba-detail-map')), findsOneWidget);
      await tester.tap(find.byKey(const Key('sitaba-detail-tab-2')));
      await tester.pumpAndSettle();
      expect(find.text('CCTV belum terhubung'), findsOneWidget);
      await tester.tap(find.byKey(const Key('sitaba-detail-tab-3')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Belum ada data kejadian atau kelurahan terdampak'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('sitaba-detail-back')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('warning-search')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('warning-search')))
            .controller!
            .text,
        'POS DUGA AIR BATANG KURANJI',
      );

      await tester.enterText(find.byKey(const Key('warning-search')), '');
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('warning-search')), '');
      await tester.pumpAndSettle();
      expect(find.text('Wilayah belum terverifikasi'), findsOneWidget);
      final unverifiedFilter = find.byKey(
        const Key('warning-area-__unverified__'),
      );
      await tester.ensureVisible(unverifiedFilter);
      await tester.pumpAndSettle();
      await tester.tap(unverifiedFilter);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('warning-count')),
        -260,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 6',
      );

      await tester.tap(find.byKey(const Key('warning-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urutan: nama pos Z–A').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('status-name-kuranji')),
        220,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('status-name-kuranji')), findsOneWidget);
      await tester.tap(find.byKey(const Key('warning-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urutan: nama pos A–Z').last);
      await tester.pumpAndSettle();

      for (final post in _posts) {
        final card = find.byKey(Key('status-open-detail-${post.$1}'));
        await tester.scrollUntilVisible(
          card,
          240,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.pumpAndSettle();
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.byKey(Key('sitaba-detail-${post.$1}')), findsOneWidget);
        expect(find.text(sitabaDisplayName(post.$2)), findsWidgets);
        await tester.tap(find.byKey(const Key('sitaba-detail-back')));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('warning-count')),
          -260,
          scrollable: find.byType(Scrollable).last,
        );
        expect(
          tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
          'Jumlah pos: 6',
        );
        expect(
          tester
              .widget<ChoiceChip>(
                find.byKey(const Key('warning-area-__unverified__')),
              )
              .selected,
          isTrue,
        );
      }
    },
  );

  testWidgets(
    'detail tabs, map, and bottom navigation fit mobile and desktop',
    (tester) async {
      for (final size in [
        const Size(320, 800),
        const Size(360, 800),
        const Size(390, 844),
        const Size(1366, 768),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                textScaler: TextScaler.linear(size.width <= 360 ? 1.35 : 1),
              ),
              child: SitabaDetailPosScreen(
                station: SitabaStation.fromJson(_station(_posts.first)),
                cacheStale: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('sitaba-detail-tabs')), findsOneWidget);
        expect(
          find.byKey(const Key('sitaba-detail-navigation')),
          findsOneWidget,
        );
        for (var index = 0; index < 4; index++) {
          await tester.ensureVisible(
            find.byKey(Key('sitaba-detail-tab-$index')),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(Key('sitaba-detail-tab-$index')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        }
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
  testWidgets('Status Siaga fits phone, tablet, and desktop widths', (
    tester,
  ) async {
    final mock = MockClient(
      (_) async => http.Response(jsonEncode(_response()), 200),
    );
    addTearDown(mock.close);
    for (final size in [
      const Size(320, 800),
      const Size(360, 800),
      const Size(390, 844),
      const Size(768, 1024),
      const Size(1366, 768),
    ]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
            child: StatusSiagaScreen(
              sitabaClient: SitabaStationApiClient(client: mock),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('warning-area-filters')), findsOneWidget);
      expect(find.byKey(const Key('warning-navigation')), findsOneWidget);
      expect(find.byKey(const Key('warning-sort')), findsOneWidget);
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  testWidgets(
    'mobile search, verified-area filter and sorting work at large text',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final mock = MockClient(
        (_) async => http.Response(jsonEncode(_response()), 200),
      );
      addTearDown(mock.close);
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
            child: StatusSiagaScreen(
              sitabaClient: SitabaStationApiClient(client: mock),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('warning-search')),
        'POS DUGA AIR BATANG KURANJI',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 1',
      );
      await tester.enterText(find.byKey(const Key('warning-search')), '');
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('warning-area-filters')),
        const Offset(-180, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('warning-area-__unverified__')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 6',
      );
      expect(find.byKey(const Key('status-name-anai')), findsOneWidget);

      await tester.tap(find.byKey(const Key('warning-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urutan: nama pos Z–A').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('status-name-mangor')), findsOneWidget);
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const Key('warning-area-__unverified__')),
            )
            .selected,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'filtered station opens its detail and returns to the same list',
    (tester) async {
      tester.view.physicalSize = const Size(800, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final mock = MockClient(
        (_) async => http.Response(jsonEncode(_response()), 200),
      );
      addTearDown(mock.close);
      await _pumpScreen(tester, SitabaStationApiClient(client: mock));

      await tester.tap(find.byKey(const Key('warning-area-__unverified__')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('warning-search')),
        'BATANG KURANJI',
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const Key('warning-count'))).data,
        'Jumlah pos: 1',
      );
      await tester.tap(find.byKey(const Key('status-open-detail-kuranji')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sitaba-detail-kuranji')), findsOneWidget);
      await tester.tap(find.byKey(const Key('sitaba-detail-back')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('warning-search')))
            .controller!
            .text,
        'BATANG KURANJI',
      );
      expect(
        tester
            .widget<ChoiceChip>(
              find.byKey(const Key('warning-area-__unverified__')),
            )
            .selected,
        isTrue,
      );
    },
  );
  testWidgets('does not invent missing readings and shows cache staleness', (
    tester,
  ) async {
    final unknown = {
      ..._station(_posts[1]),
      'water_level': null,
      'status': null,
      'measured_at': null,
      'source_retrieved_at': null,
      'measurement_stale': true,
    };
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode(_response(stations: [unknown], cacheStale: true)),
        200,
      ),
    );
    addTearDown(mock.close);
    await _pumpScreen(tester, SitabaStationApiClient(client: mock));

    expect(find.text('Belum tersedia'), findsOneWidget);
    expect(find.text('Status belum tersedia'), findsOneWidget);
    expect(find.text('Data lama'), findsOneWidget);
    expect(find.textContaining('Normal'), findsNothing);
  });

  testWidgets('shows API failure and offers retry', (tester) async {
    var calls = 0;
    final mock = MockClient((_) async {
      calls++;
      return http.Response(
        jsonEncode({
          'success': false,
          'message': 'Data SITABA belum dapat dimuat.',
        }),
        502,
      );
    });
    addTearDown(mock.close);
    await _pumpScreen(tester, SitabaStationApiClient(client: mock));
    expect(find.byKey(const Key('warning-error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('warning-retry')));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('source banner refresh reloads SITABA data', (tester) async {
    var calls = 0;
    final mock = MockClient((_) async {
      calls++;
      return http.Response(jsonEncode(_response()), 200);
    });
    addTearDown(mock.close);
    await _pumpScreen(tester, SitabaStationApiClient(client: mock));
    expect(calls, 1);
    await tester.tap(find.byKey(const Key('warning-refresh')));
    await tester.pumpAndSettle();
    expect(calls, 2);
  });
}
