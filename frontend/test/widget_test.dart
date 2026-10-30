import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:banjir_sumbar/main.dart';
import 'package:banjir_sumbar/screens/report_screen.dart';
import 'package:banjir_sumbar/screens/prakiraan_cuaca_screen.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:banjir_sumbar/models/flood_report.dart';
import 'package:banjir_sumbar/models/app_preferences.dart';
import 'package:banjir_sumbar/services/app_preferences_repository.dart';
import 'package:banjir_sumbar/services/report_api_client.dart';
import 'package:banjir_sumbar/services/report_photo_picker.dart';
import 'package:banjir_sumbar/services/report_repository.dart';
import 'package:banjir_sumbar/screens/titik_evakuasi_screen.dart';
import 'package:banjir_sumbar/screens/peta_stasiun_screen.dart';
import 'package:banjir_sumbar/screens/status_siaga_screen.dart';
import 'package:banjir_sumbar/screens/curah_hujan_screen.dart';
import 'package:banjir_sumbar/screens/donation_screen.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/evacuation_location_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/volunteer_api_client.dart';
import 'package:banjir_sumbar/services/activity_api_client.dart';
import 'package:banjir_sumbar/services/donation_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _AutomaticLocationPreferences implements AppPreferencesRepository {
  @override
  Future<AppPreferences> load() async =>
      const AppPreferences(automaticLocation: true);

  @override
  Future<void> save(AppPreferences preferences) async {}
}

class _TestEvacuationOrigin implements EvacuationOriginProvider {
  @override
  Future<LatLng> currentPosition() async => const LatLng(-0.31, 100.31);
}

Map<String, dynamic> _newsFixture(int index) {
  final articles = [
    {
      'id': 'news-aaaaaaaaaaaaaaaaaaaaaaaa',
      'title': 'Banjir Melanda Pasaman, Satu Warga Masih dalam Pencarian',
      'article_url': 'https://bnpb.go.id/berita/banjir-melanda-pasaman-satu-warga-masih-dalam-pencarian',
    },
    {
      'id': 'news-bbbbbbbbbbbbbbbbbbbbbbbb',
      'title':
          'Banjir di Kota Padang Berangsur Surut, Warga Mulai Bersihkan Rumah',
      'article_url': 'https://www.bnpb.go.id/berita/banjir-di-kota-padang-berangsur-surut-warga-mulai-bersihkan-rumah',
    },
  ];
  final article = articles[index];
  return {
    ...article,
    'summary': 'Ringkasan DATA UJI untuk memeriksa kartu berita.',
    'image_url': 'https://bnpb.go.id/data-uji-image.jpg',
    'source_name': 'BNPB',
    'status': 'published',
    'published_at': '2026-10-26T10:00:00+07:00',
  };
}

void main() {
  void expectHome(WidgetTester tester) {
    expect(find.byType(AppBar), findsOneWidget);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Beranda')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-navigation')), findsOneWidget);
    expect(find.textContaining('Kota Padang'), findsOneWidget);
  }

  Future<void> openApp(
    WidgetTester tester, {
    ReportListLoader? reportLoader,
    NewsApiClient? newsApiClient,
    AlertApiClient? alertApiClient,
    WeatherApiClient? weatherApiClient,
    EvacuationLocationApiClient? evacuationLocationApiClient,
    EvacuationOriginProvider? evacuationOriginProvider,
    AppPreferencesRepository? preferencesRepository,
    double viewportHeight = 844,
  }) async {
    tester.view.physicalSize = Size(390, viewportHeight);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      BanjirSumbarApp(
        preferencesRepository: preferencesRepository,
        reportLoader: reportLoader,
        newsApiClient: newsApiClient,
        alertApiClient:
            alertApiClient ??
            AlertApiClient(
              client: MockClient(
                (_) async => http.Response(
                  jsonEncode({'success': true, 'alerts': []}),
                  200,
                ),
              ),
            ),
        weatherApiClient: weatherApiClient,
        evacuationLocationApiClient: evacuationLocationApiClient,
        evacuationOriginProvider: evacuationOriginProvider,
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('onboarding lanjut dan Mulai membuka beranda', (tester) async {
    await openApp(tester);
    expect(find.text('Hai, Selamat Datang!'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Informasi Banjir Terkini'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Pantau Curah Hujan'), findsOneWidget);
    await tester.tap(find.text('Mulai'));
    await tester.pumpAndSettle();
    expectHome(tester);
    expect(find.text('Curah hujan'), findsOneWidget);
  });

  testWidgets(
    'menu Pengaturan membuka login admin tanpa mewajibkan login pengguna',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await openApp(tester);
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-settings')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-admin-login')),
        240,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('settings-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.ensureVisible(find.byKey(const Key('settings-admin-login')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-admin-login')));
      await tester.pumpAndSettle();
      expect(find.text('Login Admin'), findsOneWidget);
      expect(find.byKey(const Key('admin-email')), findsOneWidget);
      expect(find.byKey(const Key('admin-password')), findsOneWidget);
    },
  );

  testWidgets('Lewati membuka beranda', (tester) async {
    await openApp(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expectHome(tester);
  });

  testWidgets('beranda membuka Curah Hujan dan tombol kembali pulang', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Curah hujan'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('rainfall-error')), findsOneWidget);
    expect(find.byKey(const Key('rainfall-retry')), findsOneWidget);
    expect(find.textContaining('DATA SIMULASI'), findsNothing);

    await tester.tap(find.byKey(const Key('rainfall-back')));
    await tester.pumpAndSettle();
    expectHome(tester);
  });

  testWidgets(
    'Titik Evakuasi memakai lokasi server untuk marker, filter, dan detail',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final requests = <http.Request>[];
      final rows = [
        <String, dynamic>{
          'id': 'evac-aaaaaaaaaaaaaaaaaaaaaaaa',
          'name': 'Titik DATA UJI Padang',
          'location_type': 'evacuation_point',
          'area': 'Kota Padang',
          'subdistrict': null,
          'address': null,
          'latitude': -0.9471,
          'longitude': 100.4172,
          'facilities': null,
          'capacity': null,
          'contact': null,
          'operating_hours': null,
          'operational_status': null,
          'source_name': 'DATA UJI',
          'is_active': true,
          'updated_at': '2026-10-26T10:00:00+07:00',
        },
        <String, dynamic>{
          'id': 'evac-bbbbbbbbbbbbbbbbbbbbbbbb',
          'name': 'Posko DATA UJI Bukittinggi',
          'location_type': 'post',
          'area': 'Kota Bukittinggi',
          'subdistrict': null,
          'address': 'DATA UJI',
          'latitude': -0.305,
          'longitude': 100.3692,
          'facilities': ['DATA UJI'],
          'capacity': 20,
          'contact': null,
          'operating_hours': null,
          'operational_status': null,
          'source_name': null,
          'is_active': true,
          'updated_at': null,
        },
      ];
      final mock = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/evacuation-locations.php') {
          return http.Response(
            jsonEncode({'success': true, 'locations': rows}),
            200,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'location': rows.last}),
          200,
        );
      });
      addTearDown(mock.close);
      await tester.pumpWidget(
        MaterialApp(
          home: TitikEvakuasiScreen(
            apiClient: EvacuationLocationApiClient(client: mock),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Semua'), findsOneWidget);
      expect(
        find.byKey(
          const Key('evacuation-marker-evac-aaaaaaaaaaaaaaaaaaaaaaaa'),
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('evacuation-marker-evac-bbbbbbbbbbbbbbbbbbbbbbbb'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('evacuation-filter-routes')));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Data jalur evakuasi belum tersedia'),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('evacuation-marker-evac-aaaaaaaaaaaaaaaaaaaaaaaa'),
        ),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('evacuation-filter-all')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('evacuation-search')),
        'Bukittinggi',
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('evacuation-list')),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('evacuation-card-evac-bbbbbbbbbbbbbbbbbbbbbbbb')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('evacuation-card-evac-aaaaaaaaaaaaaaaaaaaaaaaa')),
        findsNothing,
      );
      await tester.tap(
        find.byKey(
          const Key('evacuation-detail-evac-bbbbbbbbbbbbbbbbbbbbbbbb'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detail Evakuasi'), findsOneWidget);
      expect(find.text('Posko DATA UJI Bukittinggi'), findsOneWidget);
      expect(find.text('20'), findsOneWidget);
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/evacuation-locations/detail.php' &&
              request.url.queryParameters['id'] ==
                  'evac-bbbbbbbbbbbbbbbbbbbbbbbb',
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'titik awal manual memberi urutan jarak garis lurus dan izin ditolak ditangani',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: TitikEvakuasiScreen(
            originProvider: _DeniedOriginProvider(),
            apiClient: EvacuationLocationApiClient(
              client: MockClient(
                (request) async => http.Response(
                  jsonEncode({
                    'success': true,
                    'locations': [
                      {
                        'id': 'evac-cccccccccccccccccccccccc',
                        'name': 'Lokasi DATA UJI',
                        'location_type': 'evacuation_point',
                        'area': 'Kota Padang',
                        'latitude': -0.7,
                        'longitude': 100.35,
                        'facilities': null,
                        'capacity': null,
                        'is_active': true,
                      },
                    ],
                  }),
                  200,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.byKey(const Key('evacuation-use-location')));
      await tester.pump();
      expect(find.textContaining('Izin lokasi ditolak'), findsOneWidget);

      final mapRect = tester.getRect(find.byKey(const Key('evacuation-map')));
      final map = tester.widget<FlutterMap>(
        find.byKey(const Key('evacuation-map')),
      );
      map.options.onTap!(
        TapPosition(mapRect.center, mapRect.center),
        const LatLng(-0.7, 100.35),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Titik awal: dipilih manual pada peta'), findsOneWidget);
      expect(find.text('Urutan terdekat • jarak garis lurus'), findsOneWidget);
      expect(find.textContaining('Jarak garis lurus'), findsWidgets);
      expect(
        find.textContaining('Estimasi perjalanan belum tersedia'),
        findsWidgets,
      );
    },
  );

  testWidgets('beranda menampilkan prakiraan BMKG tanpa data pengganti', (
    tester,
  ) async {
    await openApp(tester);
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Belakang Pondok'), findsOneWidget);
    expect(find.text('SIMULASI'), findsNothing);
    expect(find.textContaining('Contoh data'), findsNothing);
    expect(find.text('Lihat lokasi dan informasi yang tersedia'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Prakiraan Cuaca'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Prakiraan Cuaca'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Berita terkini'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Berita terkini'), findsOneWidget);

    await tester.tap(find.text('Curah hujan'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('rainfall-error')), findsOneWidget);
  });

  testWidgets(
    'Beranda meminta lokasi dan tidak menampilkan titik terdekat atau jarak rekaan',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final point = <String, dynamic>{
        'id': 'evac-home-point-123456789012',
        'name': 'Titik Evakuasi Data Uji',
        'location_type': 'evacuation_point',
        'area': 'Kabupaten Agam',
        'subdistrict': 'Banuhampu',
        'address': null,
        'latitude': -0.3,
        'longitude': 100.3,
        'facilities': null,
        'capacity': null,
        'contact': null,
        'operating_hours': null,
        'operational_status': null,
        'source_name': 'Fixture test',
        'is_active': true,
        'updated_at': null,
      };
      final mock = MockClient(
        (request) async => http.Response(
          jsonEncode({
            'success': true,
            'locations': [point],
          }),
          200,
        ),
      );
      addTearDown(mock.close);
      await openApp(
        tester,
        evacuationLocationApiClient: EvacuationLocationApiClient(client: mock),
        viewportHeight: 1600,
      );
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'Pilih/aktifkan lokasi untuk melihat titik terdekat',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Titik Evakuasi Data Uji'), findsNothing);
      expect(find.textContaining(' km'), findsNothing);
      await tester.drag(
        find.byKey(const Key('home-page-scroll')),
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-evacuation')));
      await tester.pumpAndSettle();
      expect(find.text('Titik Evakuasi'), findsWidgets);
      expect(find.text('Titik Evakuasi Data Uji'), findsOneWidget);
    },
  );

  testWidgets(
    'lokasi aktif menampilkan titik terdekat dan membuka ID server yang sama',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final point = <String, dynamic>{
        'id': 'evac-home-point-123456789012',
        'name': 'Titik Evakuasi Data Uji',
        'location_type': 'evacuation_point',
        'area': 'Kabupaten Agam',
        'subdistrict': 'Banuhampu',
        'address': null,
        'latitude': -0.3,
        'longitude': 100.3,
        'facilities': null,
        'capacity': null,
        'contact': null,
        'operating_hours': null,
        'operational_status': null,
        'source_name': 'Fixture test',
        'is_active': true,
        'updated_at': null,
      };
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'locations': [point],
          }),
          200,
        ),
      );
      addTearDown(mock.close);
      await openApp(
        tester,
        preferencesRepository: _AutomaticLocationPreferences(),
        evacuationOriginProvider: _TestEvacuationOrigin(),
        evacuationLocationApiClient: EvacuationLocationApiClient(client: mock),
        viewportHeight: 1600,
      );
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kabupaten Agam'), findsOneWidget);
      expect(find.textContaining('Titik Evakuasi Data Uji'), findsOneWidget);
      expect(find.textContaining(' km'), findsOneWidget);
      await tester.tap(find.byKey(const Key('open-evacuation')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('evacuation-marker-evac-home-point-123456789012')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('evacuation-detail-evac-home-point-123456789012')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ikon peringatan membuka daftar peringatan, Status Siaga tetap tersedia, dan CCTV membuka tab CCTV',
    (tester) async {
      await openApp(tester);
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home-alerts')));
      await tester.pumpAndSettle();
      expect(find.text('Peringatan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('alerts-open-station-status')));
      await tester.pumpAndSettle();
      expect(find.text('Status Siaga'), findsOneWidget);
      await tester.tap(find.byKey(const Key('warning-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alerts-back')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('CCTV'));
      await tester.pumpAndSettle();
      expect(find.text('Peta Stasiun'), findsOneWidget);
      expect(find.byKey(const Key('station-map-type-tabs')), findsOneWidget);
    },
  );

  testWidgets('kartu prakiraan dan berita dapat digeser horizontal', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final forecastDays = List.generate(3, (day) {
      final date = DateTime.utc(
        nowWib.year,
        nowWib.month,
        nowWib.day + day + 1,
        12,
      );
      return List.generate(8, (index) {
        final time = date.add(Duration(hours: (index - 4) * 3));
        return {
          'local_datetime': time.toIso8601String(),
          'weather': index % 2 == 0 ? 61 : 3,
          'weather_desc': index % 2 == 0 ? 'Hujan Ringan' : 'Berawan',
          't': 25 + index,
          'hu': 80,
          'ws': 2,
        };
      });
    }).expand((day) => day).toList();
    final newsHttp = MockClient((request) async {
      if (request.url.path.endsWith('weather-forecast.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'location': {
              'code': '13.71.01.1001',
              'name': 'Belakang Pondok',
              'level': 'village',
              'parent_code': '13.71.01',
            },
            'source_published_at': nowWib.toIso8601String(),
            'fetched_at': nowWib.toIso8601String(),
            'stale': false,
            'forecasts': forecastDays,
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'news': [_newsFixture(0), _newsFixture(1)],
        }),
        200,
      );
    });
    addTearDown(newsHttp.close);
    await openApp(
      tester,
      newsApiClient: NewsApiClient(client: newsHttp),
      weatherApiClient: WeatherApiClient(
        client: newsHttp,
        baseUrl: 'http://127.0.0.1:8000',
      ),
    );
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    final homeVerticalScroll = find.descendant(
      of: find.byKey(const Key('home-page-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-forecast-strip')),
      300,
      scrollable: homeVerticalScroll,
    );
    final forecastList = tester.widget<ListView>(
      find.byKey(const Key('home-forecast-list')),
    );
    final forecastItems =
        forecastList.childrenDelegate as SliverChildListDelegate;
    expect(forecastItems.children.length, 3);
    final horizontalScroll = find.descendant(
      of: find.byKey(const Key('home-forecast-strip')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.right,
      ),
    );
    final scrollState = tester.state<ScrollableState>(horizontalScroll);
    final offsetBefore = scrollState.position.pixels;
    await tester.drag(
      find.byKey(const Key('home-forecast-list')),
      const Offset(-180, 0),
    );
    await tester.pumpAndSettle();
    expect(scrollState.position.pixels, greaterThan(offsetBefore));
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-news-0')),
      300,
      scrollable: homeVerticalScroll,
    );
    await tester.drag(
      find.byKey(const Key('home-news-strip')),
      const Offset(-180, 0),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Banjir Melanda Pasaman, Satu Warga Masih dalam Pencarian'),
      findsOneWidget,
    );
    expect(
      find.text(
        'Banjir di Kota Padang Berangsur Surut, Warga Mulai Bersihkan Rumah',
      ),
      findsOneWidget,
    );
  });

  testWidgets('setiap kartu berita membuka URL artikel sumbernya', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final openedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'launch') {
            openedUrls.add(call.arguments['url'] as String);
          }
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final newsHttp = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'success': true,
          'news': [_newsFixture(0), _newsFixture(1)],
        }),
        200,
      ),
    );
    addTearDown(newsHttp.close);
    await openApp(tester, newsApiClient: NewsApiClient(client: newsHttp));
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    final homeVerticalScroll = find.descendant(
      of: find.byKey(const Key('home-page-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.text('Berita terkini'),
      300,
      scrollable: homeVerticalScroll,
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-news-0')),
      240,
      scrollable: homeVerticalScroll,
    );

    await tester.tap(find.byKey(const Key('home-news-0')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('home-news-strip')),
      const Offset(-240, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-news-1')));
    await tester.pumpAndSettle();
    expect(openedUrls, [
      'https://bnpb.go.id/berita/banjir-melanda-pasaman-satu-warga-masih-dalam-pencarian',
      'https://www.bnpb.go.id/berita/banjir-di-kota-padang-berangsur-surut-warga-mulai-bersihkan-rumah',
    ]);
  });

  testWidgets('kegagalan membuka berita memberi pilihan salin tautan', (
    tester,
  ) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final channel =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    channel.setMockMethodCallHandler(launcher, (_) async => false);
    channel.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') return null;
      return null;
    });
    addTearDown(() {
      channel.setMockMethodCallHandler(launcher, null);
      channel.setMockMethodCallHandler(SystemChannels.platform, null);
    });
    tester.view.physicalSize = const Size(390, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final newsHttp = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'success': true,
          'news': [_newsFixture(0)],
        }),
        200,
      ),
    );
    addTearDown(newsHttp.close);
    await openApp(tester, newsApiClient: NewsApiClient(client: newsHttp));
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    final vertical = find.descendant(
      of: find.byKey(const Key('home-page-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-news-0')),
      280,
      scrollable: vertical,
    );
    await tester.tap(find.byKey(const Key('home-news-0')));
    await tester.pumpAndSettle();
    expect(find.text('Artikel tidak dapat dibuka.'), findsOneWidget);
    await tester.tap(find.text('Salin tautan'));
    await tester.pumpAndSettle();
    expect(find.text('Tautan artikel disalin.'), findsOneWidget);
  });

  testWidgets(
    'Darurat menampilkan kontak terverifikasi yang sama dan tombol tutup',
    (tester) async {
      await openApp(tester);
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Darurat'));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('emergency-contacts-dialog')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('emergency-contact-phone-pcc-112-padang')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('emergency-contact-phone-bpbd-padang')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('emergency-contact-email-sdabk-sumbar')),
        findsOneWidget,
      );
      expect(
        find.byKey(
          const Key('emergency-contact-instagram-diskominfotik-sumbar'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Layanan Darurat Terintegrasi • PCC 112 Kota Padang'),
        findsOneWidget,
      );
      expect(find.text('Instagram Diskominfotik Sumbar'), findsOneWidget);
      await tester.tap(find.byKey(const Key('emergency-contacts-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('emergency-contacts-dialog')), findsNothing);
    },
  );

  testWidgets(
    'Peta Stasiun memakai daftar server, filter tipe gabungan dan detail ID server',
    (tester) async {
      final requests = <http.Request>[];
      Map<String, dynamic> station({
        required String id,
        required String name,
        required String type,
      }) => {
        'id': id,
        'name': name,
        'area': 'Wilayah DATA UJI',
        'street_name': null,
        'station_type': type,
        'latitude': -0.8,
        'longitude': 100.3,
        'source_name': 'DATA UJI',
        'thresholds_cm': null,
        'status': null,
        'latest_water_level': {
          'value_cm': 98,
          'measured_at': '2026-10-26T10:00:00+07:00',
        },
        'latest_rainfall': {
          'value_mm': 4,
          'measured_at': '2026-10-26T10:00:00+07:00',
        },
        'water_level_history_24h': [
          {'value_cm': 90, 'measured_at': '2026-10-26T09:00:00+07:00'},
          {'value_cm': 98, 'measured_at': '2026-10-26T10:00:00+07:00'},
        ],
        'rainfall_history_24h': [
          {'value_mm': 2, 'measured_at': '2026-10-26T09:00:00+07:00'},
          {'value_mm': 4, 'measured_at': '2026-10-26T10:00:00+07:00'},
        ],
      };
      final rows = [
        station(
          id: 'station-combined',
          name: 'DATA UJI Gabungan',
          type: 'awlr_arr',
        ),
        station(id: 'station-awlr', name: 'Pos AWLR', type: 'awlr'),
        station(id: 'station-arr', name: 'Pos ARR', type: 'arr'),
        station(id: 'station-cctv', name: 'Pos CCTV', type: 'cctv'),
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
        expect(request.url.queryParameters['id'], 'station-combined');
        return http.Response(
          jsonEncode({'success': true, 'station': rows.first}),
          200,
        );
      });
      addTearDown(mock.close);
      final api = MonitoringStationApiClient(client: mock);
      await tester.pumpWidget(
        MaterialApp(home: PetaStasiunScreen(apiClient: api)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Peta Stasiun'), findsOneWidget);
      expect(
        find.byKey(const Key('station-marker-station-combined')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('station-marker-station-awlr')),
        findsOneWidget,
      );
      expect(find.text('Status belum tersedia'), findsOneWidget);

      rows[1]['latitude'] = -1.23456;
      rows[1]['longitude'] = 101.23456;
      await tester.tap(find.byKey(const Key('station-map-refresh')));
      await tester.pumpAndSettle();
      final stationMap = tester.widget<FlutterMap>(
        find.byKey(const Key('station-map-view')),
      );
      final stationMarkerLayer = stationMap.children
          .whereType<MarkerLayer>()
          .single;
      expect(stationMarkerLayer.markers.single.point.latitude, -1.23456);
      expect(stationMarkerLayer.markers.single.point.longitude, 101.23456);
      expect(stationMap.mapController!.camera.center.latitude, -1.23456);
      expect(stationMap.mapController!.camera.center.longitude, 101.23456);

      await tester.tap(find.text('ARR').first);
      await tester.pump();
      expect(
        find.byKey(const Key('station-marker-station-combined')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('station-marker-station-arr')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('station-marker-station-awlr')),
        findsNothing,
      );
      await tester.tap(find.text('Gabungan'));
      await tester.pump();
      expect(
        find.byKey(const Key('station-marker-station-combined')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('station-marker-station-arr')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('station-map-search')),
        'Gabungan',
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('station-search-result-station-combined')),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('DATA UJI Gabungan'), findsNWidgets(2));
      await tester.tap(find.byKey(const Key('station-map-detail')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const Key('live-station-detail-loading')),
        findsNothing,
      );
      expect(find.textContaining('98 cm'), findsNWidgets(2));
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/stations/detail.php' &&
              request.url.queryParameters['id'] == 'station-combined',
        ),
        isTrue,
      );

      await tester.tap(find.byKey(const Key('live-station-tab-1')));
      await tester.pumpAndSettle();
      rows.first['latitude'] = -0.81234;
      rows.first['longitude'] = 100.41234;
      await tester.tap(find.byKey(const Key('live-station-detail-refresh')));
      await tester.pumpAndSettle();
      final detailMap = tester.widget<FlutterMap>(
        find.byKey(const Key('live-station-detail-map')),
      );
      expect(detailMap.mapController!.camera.center.latitude, -0.81234);
      expect(detailMap.mapController!.camera.center.longitude, 100.41234);
      expect(find.textContaining('-0.81234, 100.41234'), findsOneWidget);
    },
  );
  testWidgets('Donasi tidak memakai kampanye contoh dan mempertahankan tab', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = MockClient(
      (request) async => http.Response(
        jsonEncode({'success': true, 'campaigns': <Object>[]}),
        200,
        headers: {'content-type': 'application/json'},
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: DonationScreen(donationClient: DonationApiClient(client: client)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('donation-empty')), findsOneWidget);
    expect(find.byKey(const Key('donation-tabs')), findsOneWidget);
    expect(find.text('Volunteer'), findsOneWidget);
    expect(find.text('Kegiatan'), findsOneWidget);
  });

  testWidgets(
    'Volunteer memakai data API, mempertahankan isian saat gagal, dan mengirim pendaftaran',
    (tester) async {
      const id = 'volunteer-aaaaaaaaaaaaaaaaaaaaaaaa';
      final program = {
        'id': id,
        'title': 'DATA UJI Program Server',
        'description': 'Deskripsi server DATA UJI',
        'location': 'Kota DATA UJI',
        'schedule': 'Jadwal DATA UJI',
        'organizer': 'Penyelenggara UJI',
        'tasks': 'Tugas yang diberikan server',
        'requirements': 'Persyaratan server',
        'image_url': null,
        'status': 'published',
        'registration_status': 'open',
      };
      var submissions = 0;
      final mock = MockClient((request) async {
        if (request.url.path == '/api/volunteer-programs.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'programs': [program],
            }),
            200,
          );
        }
        if (request.url.path == '/api/volunteer-programs/detail.php') {
          return http.Response(
            jsonEncode({'success': true, 'program': program}),
            200,
          );
        }
        if (request.url.path == '/api/volunteer-registrations.php' &&
            request.method == 'POST') {
          submissions++;
          if (submissions == 1) {
            return http.Response(
              jsonEncode({
                'success': false,
                'message': 'Validasi pendaftaran gagal.',
                'errors': {
                  'motivation': 'Alasan belum cukup.',
                  'server_rule': 'Periksa pendaftaran DATA UJI.',
                },
              }),
              422,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'message': 'Pendaftaran diterima untuk ditinjau; bukan konfirmasi diterima.',
              'registration': {
                'id': 'vreg-aaaaaaaaaaaaaaaaaaaaaaaa',
                'status': 'received',
              },
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({'success': false, 'message': 'Unexpected request'}),
          404,
        );
      });
      addTearDown(mock.close);
      tester.view.physicalSize = const Size(900, 5000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: DonationScreen(
            volunteerClient: VolunteerApiClient(client: mock),
          ),
        ),
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('donation-tabs')),
          matching: find.text('Volunteer'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DATA UJI Program Server'), findsOneWidget);
      await tester.tap(find.byKey(const Key('volunteer-detail-$id')));
      await tester.pumpAndSettle();
      expect(find.text('Tugas yang diberikan server'), findsOneWidget);
      await tester.tap(find.byKey(const Key('volunteer-register')));
      await tester.pumpAndSettle();
      Future<void> reveal(String key) => tester.scrollUntilVisible(
        find.byKey(Key(key)),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await reveal('volunteer-submit');
      await tester.tap(find.byKey(const Key('volunteer-submit')));
      await tester.pumpAndSettle();
      await reveal('volunteer-name');
      expect(find.text('Nama lengkap wajib diisi.'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('volunteer-name')),
        'DATA UJI Pendaftar',
      );
      await reveal('volunteer-place-of-birth');
      await tester.enterText(
        find.byKey(const Key('volunteer-place-of-birth')),
        'Padang DATA UJI',
      );
      await reveal('volunteer-date-of-birth');
      tester
              .widget<TextFormField>(
                find.byKey(const Key('volunteer-date-of-birth')),
              )
              .controller!
              .text =
          '2000-02-29';
      final nameController = tester
          .widget<TextFormField>(find.byKey(const Key('volunteer-name')))
          .controller!;
      await reveal('volunteer-whatsapp');
      await tester.enterText(
        find.byKey(const Key('volunteer-whatsapp')),
        '081234567890',
      );
      await reveal('volunteer-email');
      await tester.enterText(
        find.byKey(const Key('volunteer-email')),
        'data-uji@example.test',
      );
      await reveal('volunteer-domicile');
      await tester.enterText(
        find.byKey(const Key('volunteer-domicile')),
        'Domisili DATA UJI',
      );
      await reveal('volunteer-social-media');
      await tester.enterText(
        find.byKey(const Key('volunteer-social-media')),
        'https://example.test/uji',
      );
      await reveal('volunteer-motivation');
      await tester.enterText(
        find.byKey(const Key('volunteer-motivation')),
        'Alasan pendaftaran DATA UJI cukup panjang.',
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('volunteer-consent')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      final consentCheckbox = find.descendant(
        of: find.byKey(const Key('volunteer-consent')),
        matching: find.byType(Checkbox),
      );
      await tester.ensureVisible(consentCheckbox);
      await tester.pumpAndSettle();
      await tester.tap(consentCheckbox);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const Key('volunteer-consent')),
            )
            .value,
        isTrue,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('volunteer-submit')),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      for (final key in [
        'volunteer-name',
        'volunteer-place-of-birth',
        'volunteer-date-of-birth',
        'volunteer-whatsapp',
        'volunteer-email',
        'volunteer-domicile',
        'volunteer-social-media',
        'volunteer-motivation',
      ]) {
        await reveal(key);
        final field = tester.widget<TextFormField>(find.byKey(Key(key)));
        expect(
          field.validator?.call(field.controller?.text),
          isNull,
          reason: key,
        );
      }
      expect(
        tester.state<FormFieldState<bool>>(find.byType(FormField<bool>)).value,
        isTrue,
      );
      tester.view.physicalSize = const Size(390, 1000);
      await tester.pumpAndSettle();
      tester
          .widget<FilledButton>(find.byKey(const Key('volunteer-submit')))
          .onPressed!();
      await tester.pumpAndSettle();
      expect(submissions, 1);
      expect(find.text('Alasan belum cukup.'), findsOneWidget);
      expect(
        find.text('server_rule: Periksa pendaftaran DATA UJI.'),
        findsOneWidget,
      );
      final motivationRect = tester.getRect(
        find.byKey(const Key('volunteer-motivation')),
      );
      final formViewport = tester.getRect(
        find
            .descendant(
              of: find.byKey(const Key('volunteer-registration-form-scroll')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(motivationRect.top, greaterThanOrEqualTo(formViewport.top));
      expect(motivationRect.bottom, lessThanOrEqualTo(formViewport.bottom));
      expect(find.text('Alasan belum cukup.'), findsOneWidget);
      expect(nameController.text, 'DATA UJI Pendaftar');
      tester.view.physicalSize = const Size(900, 5000);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('volunteer-submit')));
      await tester.pumpAndSettle();
      expect(submissions, 2);
      expect(find.byKey(const Key('volunteer-submitted')), findsOneWidget);
      expect(find.textContaining('bukan konfirmasi diterima'), findsOneWidget);
    },
  );

  testWidgets('tab Kegiatan tetap tersedia tanpa mengubah alur Donasi', (
    tester,
  ) async {
    final activity = {
      'id': 'activity-aaaaaaaaaaaaaaaaaaaaaaaa',
      'volunteer_program_id': null,
      'title': 'Dokumentasi DATA UJI',
      'summary': 'Ringkasan DATA UJI kegiatan.',
      'content': 'Isi lengkap DATA UJI kegiatan.',
      'location': 'Lokasi DATA UJI',
      'event_date': '2026-10-26T10:00:00+07:00',
      'image_url': null,
      'source_name': 'DATA UJI',
      'organizer': '',
      'status': 'published',
      'published_at': '2026-10-26T10:00:00+07:00',
    };
    final activityClient = ActivityApiClient(
      client: MockClient((request) async {
        if (request.url.path == '/api/activities.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'activities': [activity],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'activity': activity}),
          200,
        );
      }),
      baseUrl: 'http://localhost',
    );
    await tester.pumpWidget(
      MaterialApp(home: DonationScreen(activityClient: activityClient)),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('donation-tabs')),
        matching: find.text('Kegiatan'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('activity-card-activity-aaaaaaaaaaaaaaaaaaaaaaaa')),
      findsOneWidget,
    );
    await tester.tap(find.text('Baca Selengkapnya'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Kegiatan'), findsOneWidget);
    expect(find.text('Isi lengkap DATA UJI kegiatan.'), findsOneWidget);
    expect(find.text('Lokasi DATA UJI'), findsOneWidget);
  });
  testWidgets(
    'Laporan filter, pencarian gabungan, detail, dan navigasi dari Beranda',
    (tester) async {
      ReportRepository.instance.resetToSamples();
      await openApp(
        tester,
        reportLoader: () async => ReportRepository.instance.reports,
      );
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('home-navigation')),
          matching: find.text('Laporan'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('Laporan'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('report-navigation')), findsOneWidget);
      expect(find.textContaining('Simulasi'), findsNothing);
      expect(
        find.byKey(const Key('report-card-report-simulation-001')),
        findsOneWidget,
      );
      expect(
        find
            .byType(Image)
            .evaluate()
            .where(
              (element) =>
                  element.widget is Image &&
                  (element.widget as Image).image is NetworkImage,
            ),
        isNotEmpty,
      );
      tester
          .widget<IconButton>(find.byKey(const Key('report-settings')))
          .onPressed!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Pengaturan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .getTopLeft(
              find.byKey(const Key('report-card-report-simulation-001')),
            )
            .dy,
        lessThan(
          tester
              .getTopLeft(
                find.byKey(const Key('report-card-report-simulation-002')),
              )
              .dy,
        ),
      );

      await tester.tap(find.byKey(const Key('report-filter-verified')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('report-card-report-simulation-001')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('report-card-report-simulation-002')),
        findsNothing,
      );

      await tester.drag(
        find.byKey(const Key('report-filters')),
        const Offset(-300, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-filter-pending')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('report-search')),
        'Bukittinggi',
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('report-card-report-simulation-002')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('report-card-report-simulation-003')),
        findsNothing,
      );
      await tester.enterText(find.byKey(const Key('report-search')), 'Padang');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-empty-state')), findsOneWidget);

      await tester.enterText(find.byKey(const Key('report-search')), '');
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('report-card-report-simulation-002')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detail Laporan'), findsOneWidget);
      expect(find.text('Jalan Sudirman, Kota Bukittinggi'), findsOneWidget);
      expect(find.text('8 cm'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Menunggu'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Menunggu'), findsWidgets);
      expect(find.textContaining('Foto tidak tersedia'), findsOneWidget);
      expect(find.textContaining('Kontak'), findsNothing);
      await tester.tap(find.byKey(const Key('report-detail-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-back')));
      await tester.pumpAndSettle();
      expectHome(tester);
    },
  );

  testWidgets(
    'Form Laporan memvalidasi dan hanya menampilkan sukses dari respons API',
    (tester) async {
      ReportRepository.instance.resetToSamples();
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final image = await rootBundle.load('assets/images/logo_aplikasi.png');
      final submitter = _FakeReportSubmitter();
      var listLoads = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(useMaterial3: true),
          home: ReportScreen(
            photoPicker: _FakeReportPhotoPicker(image.buffer.asUint8List()),
            eventTimePicker: _fakeEventTimePicker,
            submitter: submitter,
            reportLoader: () async {
              listLoads++;
              final existing = ReportRepository.instance.reports;
              return listLoads == 1
                  ? existing
                  : [
                      FloodReport(
                        id: 'report-server-test-001',
                        location: 'Jalan Gajah Mada, Kota Padang',
                        description: 'Genangan terlihat di badan jalan.',
                        reportedAt: DateTime(2026, 10, 26, 10),
                        occurredAt: DateTime(2026, 10, 26, 9),
                        status: FloodReportStatus.pending,
                        isSimulation: false,
                      ),
                      ...existing,
                    ];
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-create')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Simulasi'), findsNothing);
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Masukkan lokasi di Sumatra Barat (minimal 3 karakter).'),
        findsOneWidget,
      );
      expect(
        find.text('Deskripsi minimal 10 karakter agar kondisi jelas.'),
        findsOneWidget,
      );
      expect(find.text('Pilih foto kondisi genangan.'), findsOneWidget);
      expect(find.text('Waktu kejadian wajib diisi.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('report-location-input')),
        'Jalan Gajah Mada, Kota Padang',
      );
      await tester.enterText(
        find.byKey(const Key('report-description-input')),
        'Genangan terlihat di badan jalan.',
      );
      await tester.enterText(find.byKey(const Key('report-depth-input')), '0');
      await tester.ensureVisible(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-photo-preview')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('report-photo-replace')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-photo-replace')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-photo-preview')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('report-photo-remove')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-photo-remove')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-photo-preview')), findsNothing);
      await tester.ensureVisible(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('report-event-time')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('report-event-time')),
        180,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('report-form-scrollable')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('report-event-time')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Okt 2026'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('report-depth-input')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('report-depth-input')), '0');
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Tinggi genangan harus berupa angka lebih dari 0 cm.'),
        findsOneWidget,
      );
      expect(ReportRepository.instance.reports.length, 3);

      await tester.ensureVisible(find.byKey(const Key('report-depth-input')));
      await tester.enterText(
        find.byKey(const Key('report-depth-input')),
        '12.5',
      );
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.tap(
        find.byKey(const Key('report-submit')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(ReportRepository.instance.reports.length, 3);
      expect(submitter.calls, 1);
      expect(find.byKey(const Key('report-saved-dialog')), findsOneWidget);
      expect(find.text('Laporan berhasil dikirim'), findsOneWidget);
      expect(find.textContaining('ID: report-server-test-001'), findsOneWidget);
      expect(find.textContaining('Status: Menunggu'), findsOneWidget);
      expect(listLoads, 2);
      await tester.tap(find.byKey(const Key('report-saved-close')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('report-card-report-server-test-001')),
        findsOneWidget,
      );
      ReportRepository.instance.resetToSamples();
    },
  );

  testWidgets(
    'HTTP 422 menampilkan rincian field dan mempertahankan isian serta foto',
    (tester) async {
      ReportRepository.instance.resetToSamples();
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final image = await rootBundle.load('assets/images/logo_aplikasi.png');
      await tester.pumpWidget(
        MaterialApp(
          home: ReportFormScreen(
            photoPicker: _FakeReportPhotoPicker(image.buffer.asUint8List()),
            eventTimePicker: _fakeEventTimePicker,
            submitter: _FakeReportSubmitter(
              error: const ReportApiException(
                message: 'Validasi laporan gagal.',
                statusCode: 422,
                fieldErrors: {
                  'location': 'Lokasi ditolak oleh server.',
                  'latitude': 'Titik tidak valid menurut server.',
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('report-location-input')),
        'Jalan Gajah Mada, Kota Padang',
      );
      await tester.enterText(
        find.byKey(const Key('report-description-input')),
        'Genangan terlihat di badan jalan.',
      );
      await tester.tap(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-event-time')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Validasi laporan gagal.'), findsOneWidget);
      expect(find.text('Lokasi ditolak oleh server.'), findsOneWidget);
      expect(find.byKey(const Key('report-coordinate-error')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('report-location-input')),
            )
            .controller!
            .text,
        'Jalan Gajah Mada, Kota Padang',
      );
      expect(find.byKey(const Key('report-photo-preview')), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('report-submit')))
            .onPressed,
        isNotNull,
      );
      expect(ReportRepository.instance.reports.length, 3);
      ReportRepository.instance.resetToSamples();
    },
  );

  testWidgets(
    'kartu Curah Hujan membuka riwayat dari API menggunakan ID server',
    (tester) async {
      final requests = <http.Request>[];
      final station = <String, dynamic>{
        'id': 'station-rainfall-server',
        'name': 'Pos DATA UJI',
        'area': 'Kota Padang',
        'street_name': null,
        'station_type': 'awlr_arr',
        'latitude': -0.9,
        'longitude': 100.4,
        'source_name': 'DATA UJI',
        'thresholds_cm': null,
        'status': null,
        'latest_water_level': null,
        'latest_rainfall': {
          'value_mm': 12.5,
          'measured_at': '2026-10-26T10:00:00+07:00',
        },
        'water_level_history_24h': <Object>[],
        'rainfall_history_24h': [
          {'value_mm': 8, 'measured_at': '2026-10-26T09:00:00+07:00'},
          {'value_mm': 12.5, 'measured_at': '2026-10-26T10:00:00+07:00'},
        ],
      };
      final mock = MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/api/stations.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'stations': [station],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'station': station}),
          200,
        );
      });
      addTearDown(mock.close);
      await tester.pumpWidget(
        MaterialApp(
          home: CurahHujanScreen(
            apiClient: MonitoringStationApiClient(client: mock),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Pengamatan curah hujan (mm)'),
        findsOneWidget,
      );
      expect(find.text('12.5 mm'), findsOneWidget);
      await tester.tap(
        find.byKey(const Key('rainfall-station-station-rainfall-server')),
      );
      await tester.pumpAndSettle();
      expect(
        requests.any(
          (request) =>
              request.url.path == '/api/stations/detail.php' &&
              request.url.queryParameters['id'] == 'station-rainfall-server',
        ),
        isTrue,
      );
      expect(find.byKey(const Key('live-rainfall-chart')), findsOneWidget);
      expect(find.textContaining('12.5 mm'), findsOneWidget);
    },
  );

  testWidgets(
    'prakiraan BMKG menampilkan slot tersedia dan detail jam terpilih',
    (tester) async {
      final now = DateTime.now().toUtc();
      final first = now.add(const Duration(hours: 2));
      final second = now.add(const Duration(hours: 5));
      Map<String, Object?> slot(
        DateTime time,
        int temperature,
        String condition,
      ) => {
        'local_datetime': time.toIso8601String(),
        'weather': 61,
        'weather_desc': condition,
        't': temperature,
        'hu': 0,
        'ws': 0,
        'wd': 'N',
        'tcc': 0,
        'vs_text': '10 km',
      };
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('weather-locations.php')) {
          final query = request.url.queryParameters;
          if (query.containsKey('code')) {
            return http.Response(
              jsonEncode({
                'success': true,
                'hierarchy': [
                  {
                    'code': '13.71',
                    'name': 'Kota Padang',
                    'level': 'city',
                    'parent_code': null,
                  },
                  {
                    'code': '13.71.01',
                    'name': 'Padang Selatan',
                    'level': 'district',
                    'parent_code': '13.71',
                  },
                  {
                    'code': '13.71.01.1001',
                    'name': 'Belakang Pondok',
                    'level': 'village',
                    'parent_code': '13.71.01',
                  },
                ],
              }),
              200,
            );
          }
          if (query['parent_code'] == '13.71') {
            return http.Response(
              jsonEncode({
                'success': true,
                'locations': [
                  {
                    'code': '13.71.01',
                    'name': 'Padang Selatan',
                    'level': 'district',
                    'parent_code': '13.71',
                  },
                ],
              }),
              200,
            );
          }
          if (query['parent_code'] == '13.71.01') {
            return http.Response(
              jsonEncode({
                'success': true,
                'locations': [
                  {
                    'code': '13.71.01.1001',
                    'name': 'Belakang Pondok',
                    'level': 'village',
                    'parent_code': '13.71.01',
                  },
                ],
              }),
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'success': true,
              'locations': [
                {
                  'code': '13.71',
                  'name': 'Kota Padang',
                  'level': 'city',
                  'parent_code': null,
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
            'source_published_at': now.toIso8601String(),
            'fetched_at': now.toIso8601String(),
            'stale': false,
            'forecasts': [
              slot(first, 0, 'Hujan Ringan'),
              slot(second, 25, 'Berawan'),
            ],
          }),
          200,
        );
      });
      addTearDown(mock.close);
      await tester.pumpWidget(
        MaterialApp(
          home: PrakiraanCuacaScreen(
            apiClient: WeatherApiClient(
              client: mock,
              baseUrl: 'http://127.0.0.1:8000',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Belakang Pondok, Padang Selatan, Kota Padang'),
        findsOneWidget,
      );
      expect(find.text('Hujan Ringan'), findsOneWidget);
      expect(find.byKey(const Key('weather-village')), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('forecast-temperature'))).data,
        '0\u00B0 C',
      );
      final slotButtons = find.byWidgetPredicate(
        (widget) =>
            widget.key is ValueKey<String> &&
            (widget.key as ValueKey<String>).value.startsWith('weather-slot-'),
      );
      await tester.tap(slotButtons.last);
      await tester.pumpAndSettle();
      expect(find.text('Berawan'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('forecast-temperature'))).data,
        '25\u00B0 C',
      );
      expect(find.text('Kelembapan: 0%'), findsOneWidget);
    },
  );

  testWidgets('Status Siaga menyaring data API dan membuka ID server', (
    tester,
  ) async {
    final requests = <http.Request>[];
    Map<String, dynamic> serverStation({
      required String id,
      required String name,
      required String area,
      required String status,
    }) => {
      'id': id,
      'name': name,
      'area': area,
      'street_name': null,
      'station_type': 'awlr',
      'latitude': -0.9,
      'longitude': 100.4,
      'source_name': 'DATA UJI',
      'thresholds_cm': null,
      'status': status,
      'latest_water_level': {
        'value_cm': 100,
        'measured_at': '2026-10-26T10:00:00+07:00',
      },
      'latest_rainfall': null,
      'water_level_history_24h': [
        {'value_cm': 90, 'measured_at': '2026-10-26T09:00:00+07:00'},
        {'value_cm': 100, 'measured_at': '2026-10-26T10:00:00+07:00'},
      ],
      'rainfall_history_24h': <Object>[],
    };
    final rows = [
      serverStation(
        id: 'station-server-padang',
        name: 'Pos DATA UJI Padang',
        area: 'Kota Padang',
        status: 'waspada',
      ),
      serverStation(
        id: 'station-server-solok',
        name: 'Pos DATA UJI Solok',
        area: 'Kota Solok',
        status: 'bahaya',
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
      return http.Response(
        jsonEncode({'success': true, 'station': rows.last}),
        200,
      );
    });
    addTearDown(mock.close);
    await tester.pumpWidget(
      MaterialApp(
        home: StatusSiagaScreen(
          apiClient: MonitoringStationApiClient(client: mock),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Jumlah pos: 2'), findsOneWidget);
    expect(find.text('100 cm'), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('warning-area-Kota Solok')));
    await tester.pumpAndSettle();
    expect(find.text('Jumlah pos: 1'), findsOneWidget);
    expect(
      find.byKey(const Key('status-card-station-server-solok')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('status-card-station-server-padang')),
      findsNothing,
    );

    await tester.tap(
      find.byKey(const Key('status-station-station-server-solok')),
    );
    await tester.pumpAndSettle();
    expect(
      requests.any(
        (request) =>
            request.url.path == '/api/stations/detail.php' &&
            request.url.queryParameters['id'] == 'station-server-solok',
      ),
      isTrue,
    );
    expect(find.byKey(const Key('live-station-source-banner')), findsOneWidget);
  });
}

class _FakeReportPhotoPicker implements ReportPhotoPicker {
  _FakeReportPhotoPicker(this.bytes);
  final Uint8List bytes;
  int picks = 0;

  @override
  Future<ReportPhotoSelection?> pickImage() async {
    picks++;
    return ReportPhotoSelection(bytes: bytes, name: 'foto-simulasi.png');
  }
}

class _FakeReportSubmitter implements ReportSubmitter {
  _FakeReportSubmitter({this.error});

  final ReportApiException? error;
  int calls = 0;

  @override
  Future<ReportSubmissionReceipt> sendReport({
    required String location,
    required String description,
    required Uint8List photoBytes,
    required String photoName,
    required DateTime occurredAt,
    double? floodDepthCm,
    double? latitude,
    double? longitude,
  }) async {
    calls++;
    if (error != null) throw error!;
    return const ReportSubmissionReceipt(
      id: 'report-server-test-001',
      status: 'menunggu',
    );
  }
}

Future<DateTime?> _fakeEventTimePicker(
  BuildContext context,
  DateTime? current,
) async => DateTime(2026, 10, 23, 12);

class _DeniedOriginProvider implements EvacuationOriginProvider {
  @override
  Future<LatLng> currentPosition() async =>
      throw const EvacuationLocationException(
        'Izin lokasi ditolak. Pilih titik awal manual dengan mengetuk peta.',
      );
}
