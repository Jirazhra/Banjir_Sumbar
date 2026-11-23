import 'dart:convert';

import 'package:banjir_sumbar/screens/home_placeholder_screen.dart';
import 'package:banjir_sumbar/services/evacuation_location_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Beranda tetap terbaca pada HP kecil dan text scaling besar', (
    tester,
  ) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final launchedUrls = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async {
          if (call.method == 'launch') {
            launchedUrls.add(call.arguments['url'] as String);
          }
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, null),
    );

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.35;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final clients = _homeClients();
    addTearDown(clients.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePlaceholderScreen(
          weatherApiClient: WeatherApiClient(client: clients.weather),
          newsApiClient: NewsApiClient(client: clients.news),
          evacuationLocationApiClient: EvacuationLocationApiClient(
            client: clients.evacuation,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    _expectNoLayoutError(tester, 'pemuatan awal');
    expect(find.text('Beranda'), findsNWidgets(2));
    expect(find.byKey(const Key('home-navigation')), findsOneWidget);
    expect(find.text('23°–29°C'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('home-current-temperature'))).height,
      lessThan(70),
      reason: 'Suhu harus tetap satu baris pada skala teks 1,35',
    );
    expect(find.byKey(const Key('home-current-condition')), findsOneWidget);
    expect(find.byKey(const Key('home-current-source')), findsOneWidget);
    expect(find.byKey(const Key('home-current-valid-time')), findsOneWidget);
    for (final label in ['Peta', 'CCTV', 'Darurat']) {
      final action = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, label),
      );
      expect(action.onPressed, isNotNull, reason: '$label harus tetap aktif');
    }
    final currentIcon = tester.widget<Image>(
      find.byKey(const Key('home-current-weather-icon')),
    );
    expect(currentIcon.fit, BoxFit.contain);
    expect(
      (currentIcon.image as AssetImage).assetName,
      'assets/weather/berawan.png',
    );
    expect(currentIcon.width, inInclusiveRange(100, 130));
    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpAndSettle();
    _expectNoLayoutError(tester, 'layout HP 320 × 800');
    expect(find.text('23°–29°C'), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('home-current-temperature'))).height,
      lessThan(70),
      reason: 'Suhu harus tetap satu baris pada lebar 320 px',
    );
    expect(find.byKey(const Key('home-current-condition')), findsOneWidget);
    expect(find.byKey(const Key('home-current-source')), findsOneWidget);
    expect(
      tester
          .widget<Image>(find.byKey(const Key('home-current-weather-icon')))
          .width,
      inInclusiveRange(100, 130),
    );
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    _expectNoLayoutError(tester, 'layout HP 390 × 800');
    expect(find.text('23°–29°C'), findsOneWidget);
    expect(find.byKey(const Key('home-current-condition')), findsOneWidget);
    expect(find.byKey(const Key('home-current-source')), findsOneWidget);
    expect(
      tester
          .widget<Image>(find.byKey(const Key('home-current-weather-icon')))
          .fit,
      BoxFit.contain,
    );
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    final verticalScroll = find.descendant(
      of: find.byKey(const Key('home-page-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-forecast-card-0')),
      220,
      scrollable: verticalScroll,
    );
    _expectNoLayoutError(tester, 'prakiraan tampil');
    expect(find.byKey(const Key('home-forecast-card-0')), findsOneWidget);
    final forecastIcon = tester.widget<Image>(
      find.byKey(const Key('home-forecast-weather-icon-0')),
    );
    expect(forecastIcon.fit, BoxFit.contain);
    expect(
      (forecastIcon.image as AssetImage).assetName,
      'assets/weather/berawan.png',
    );
    await tester.scrollUntilVisible(
      find.text('Berita terkini'),
      220,
      scrollable: verticalScroll,
    );
    _expectNoLayoutError(tester, 'berita tampil');
    expect(find.byKey(const Key('home-news-strip')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-news-0')),
      220,
      scrollable: verticalScroll,
    );
    final newsImage = tester.widget<Image>(
      find.byKey(
        const Key('featured-news-image-news-aaaaaaaaaaaaaaaaaaaaaaaa'),
      ),
    );
    expect(
      (newsImage.image as NetworkImage).url,
      'https://example.test/news.jpg',
    );
    expect(find.text('Sumber uji · 3 Nov 2026, 08.00 WIB'), findsOneWidget);
    expect(find.textContaining('2026-11-03T08:00:00'), findsNothing);
    await tester.tap(find.byKey(const Key('home-news-0')));
    await tester.pumpAndSettle();
    expect(launchedUrls, ['https://example.test/article']);
    await tester.pumpAndSettle();
    _expectNoLayoutError(tester, 'seluruh Beranda selesai dirender');
  });
}

void _expectNoLayoutError(WidgetTester tester, String phase) {
  final error = tester.takeException();
  expect(error, isNull, reason: '$phase: $error');
}

({
  MockClient weather,
  MockClient news,
  MockClient evacuation,
  void Function() close,
})
_homeClients() {
  final weather = MockClient((request) async {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final days = List.generate(6, (index) {
      final day = DateTime(now.year, now.month, now.day + index, 12);
      final date =
          '${day.year.toString().padLeft(4, '0')}-'
          '${day.month.toString().padLeft(2, '0')}-'
          '${day.day.toString().padLeft(2, '0')}T12:00:00+07:00';
      return {
        'local_datetime': date,
        'weather': 3,
        'weather_desc': 'Berawan',
        'source': 'BMKG',
        'temperature_min': 23,
        'temperature_max': 29,
      };
    });
    return http.Response(
      jsonEncode({
        'success': true,
        'location': {
          'code': '13.71.01.1001',
          'name': 'Lokasi Uji',
          'level': 'village',
          'parent_code': '13.71.01',
        },
        'source_published_at': now.toIso8601String(),
        'fetched_at': now.toIso8601String(),
        'stale': false,
        'forecasts': days,
      }),
      200,
    );
  });
  final news = MockClient(
    (_) async => http.Response(
      jsonEncode({
        'success': true,
        'news': [
          {
            'id': 'news-aaaaaaaaaaaaaaaaaaaaaaaa',
            'title': 'Judul berita uji dari API',
            'summary': 'Ringkasan uji',
            'image_url': 'https://example.test/news.jpg',
            'source_name': 'Sumber uji',
            'article_url': 'https://example.test/article',
            'status': 'published',
            'published_at': '2026-11-03T08:00:00+07:00',
          },
        ],
      }),
      200,
    ),
  );
  final evacuation = MockClient(
    (_) async =>
        http.Response(jsonEncode({'success': true, 'locations': []}), 200),
  );
  return (
    weather: weather,
    news: news,
    evacuation: evacuation,
    close: () {
      weather.close();
      news.close();
      evacuation.close();
    },
  );
}
