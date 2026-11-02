import 'dart:async';
import 'dart:convert';

import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/screens/titik_evakuasi_screen_v2.dart';
import 'package:banjir_sumbar/services/evacuation_location_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  const locations = [
    {
      'id': 'evac-point-42',
      'name': 'Titik Evakuasi Batang Arau',
      'location_type': 'evacuation_point',
      'area': 'Kota Padang',
      'subdistrict': 'Padang Selatan',
      'address': 'Jalan Batang Arau',
      'latitude': -0.95,
      'longitude': 100.36,
      'facilities': ['Air bersih', 'Toilet'],
      'capacity': 120,
      'operational_status': 'Buka',
      'is_active': true,
    },
    {
      'id': 'evac-post-17',
      'name': 'Posko Kuranji',
      'location_type': 'post',
      'area': 'Kota Padang',
      'address': 'Jalan Kuranji',
      'latitude': -0.90,
      'longitude': 100.42,
      'facilities': ['Ruang istirahat'],
      'capacity': 80,
      'operational_status': 'Buka',
      'is_active': true,
    },
  ];

  Map<String, Object?> listPayload(List<Map<String, Object?>> rows) => {
    'success': true,
    'locations': rows,
  };

  Future<void> showPage(
    WidgetTester tester, {
    Size size = const Size(1440, 1000),
    required http.Client client,
    EvacuationOriginProvider? originProvider,
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: TitikEvakuasiWebScreen(
          apiClient: EvacuationLocationApiClient(
            client: client,
            baseUrl: 'http://127.0.0.1:8001',
          ),
          originProvider: originProvider ?? _OriginProvider(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('desktop memakai shell Web dan marker memakai koordinat API', (
    tester,
  ) async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/evacuation-locations.php');
      return http.Response(jsonEncode(listPayload(locations)), 200);
    });
    await showPage(tester, client: client);

    expect(find.byKey(const Key('evacuation-web-screen')), findsOneWidget);
    expect(
      find.byKey(const Key('evacuation-web-nav-Titik Evakuasi')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('evacuation-web-sidebar-header')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('evacuation-web-footer')), findsOneWidget);
    expect(find.text('Jalan Batang Arau'), findsOneWidget);
    expect(find.text('Kapasitas: 120'), findsOneWidget);

    final map = tester.widget<FlutterMap>(
      find.byKey(const Key('evacuation-web-map')),
    );
    final markerLayer = map.children.whereType<MarkerLayer>().single;
    expect(
      markerLayer.markers.map((marker) => marker.point),
      contains(const LatLng(-0.95, 100.36)),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('pemuatan tertunda menampilkan indikator loading', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final pending = Completer<http.Response>();
    await tester.pumpWidget(
      MaterialApp(
        home: TitikEvakuasiWebScreen(
          apiClient: EvacuationLocationApiClient(
            client: MockClient((_) => pending.future),
            baseUrl: 'http://127.0.0.1:8001',
          ),
          originProvider: _OriginProvider(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('evacuation-web-loading')), findsOneWidget);
    pending.complete(http.Response(jsonEncode(listPayload(locations)), 200));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('evacuation-web-card-evac-point-42')),
      findsOneWidget,
    );
  });

  testWidgets('detail memakai ID kartu yang dipilih, bukan ID pengganti', (
    tester,
  ) async {
    await showPage(
      tester,
      client: MockClient(
        (_) async => http.Response(jsonEncode(listPayload(locations)), 200),
      ),
    );

    tester
        .widget<GestureDetector>(
          find.byKey(const Key('evacuation-web-marker-evac-point-42')),
        )
        .onTap!();
    await tester.pumpAndSettle();
    final selectedCard = tester.widget<Card>(
      find.byKey(const Key('evacuation-web-location-evac-point-42')),
    );
    expect(selectedCard.color, const Color(0xFF2186E5));

    await tester.tap(
      find.byKey(const Key('evacuation-web-detail-evac-point-42')),
    );
    await tester.pumpAndSettle();
    final detail = tester.widget<EvacuationDetailScreen>(
      find.byType(EvacuationDetailScreen),
    );
    expect(detail.locationId, 'evac-point-42');
    expect(detail.initialLocation?.id, detail.locationId);
  });

  testWidgets('izin lokasi hanya diminta ketika Posko Terdekat dipilih', (
    tester,
  ) async {
    final origin = _OriginProvider();
    await showPage(
      tester,
      client: MockClient(
        (_) async => http.Response(jsonEncode(listPayload(locations)), 200),
      ),
      originProvider: origin,
    );

    expect(origin.calls, 0);
    expect(find.textContaining('Jarak yang ditampilkan'), findsNothing);
    expect(
      find.textContaining('belum diurutkan berdasarkan jarak'),
      findsNothing,
    );

    await tester.tap(find.text('Posko Terdekat'));
    await tester.pumpAndSettle();
    expect(origin.calls, 1);
    expect(find.textContaining('jarak garis lurus'), findsWidgets);
    expect(find.textContaining('rute'), findsWidgets);
  });

  testWidgets('penolakan lokasi memberi penjelasan dan coba lagi', (
    tester,
  ) async {
    final origin = _OriginProvider(deny: true);
    await showPage(
      tester,
      client: MockClient(
        (_) async => http.Response(jsonEncode(listPayload(locations)), 200),
      ),
      originProvider: origin,
    );

    await tester.tap(find.text('Posko Terdekat'));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('evacuation-web-location-denied')),
      findsOneWidget,
    );
    expect(find.textContaining('Izin lokasi ditolak'), findsOneWidget);
    expect(find.byKey(const Key('evacuation-web-no-origin')), findsOneWidget);
    expect(
      find.textContaining('belum diurutkan berdasarkan jarak'),
      findsOneWidget,
    );
  });

  testWidgets(
    'layar sempit menaruh footer setelah konten yang dapat di-scroll',
    (tester) async {
      await showPage(
        tester,
        size: const Size(390, 844),
        client: MockClient(
          (_) async => http.Response(jsonEncode(listPayload(locations)), 200),
        ),
      );

      final scroll = find.byKey(const Key('evacuation-web-scroll'));
      final footer = find.byKey(const Key('evacuation-web-footer'));
      expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
      final contact = find.byKey(const Key('evacuation-web-footer-contacts'));
      await tester.ensureVisible(contact);
      await tester.pumpAndSettle();
      expect(tester.getRect(contact).bottom, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('kegagalan API menampilkan retry dan data kosong tidak direka', (
    tester,
  ) async {
    var requests = 0;
    final client = MockClient((_) async {
      requests++;
      if (requests == 1) {
        return http.Response('{"success":false,"message":"offline"}', 503);
      }
      return http.Response(jsonEncode(listPayload(const [])), 200);
    });
    await showPage(tester, client: client);
    expect(find.byKey(const Key('evacuation-web-error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('evacuation-web-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('evacuation-web-empty')), findsOneWidget);
    expect(find.text('Belum ada lokasi evakuasi tersedia.'), findsOneWidget);
    expect(find.text('Kota Padang'), findsNothing);
  });
}

class _OriginProvider implements EvacuationOriginProvider {
  _OriginProvider({this.deny = false});

  final bool deny;
  int calls = 0;

  @override
  Future<LatLng> currentPosition() async {
    calls++;
    if (deny) {
      throw const EvacuationLocationException('Izin lokasi ditolak.');
    }
    return const LatLng(-0.91, 100.40);
  }
}
