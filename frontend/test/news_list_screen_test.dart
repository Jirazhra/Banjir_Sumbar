import 'dart:convert';

import 'package:banjir_sumbar/screens/news_list_screen.dart';
import 'package:banjir_sumbar/screens/home_placeholder_screen.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _item(String id) => {
  'id': id,
  'title': 'DATA UJI $id',
  'summary': 'Ringkasan DATA UJI',
  'image_url': 'https://images.example.test/photo.jpg',
  'source_name': 'Sumber DATA UJI',
  'article_url': 'https://source.example.test/article',
  'status': 'published',
  'published_at': '2026-11-03T11:24:00+07:00',
};

void main() {
  testWidgets('Beranda membuka daftar lewat Lihat Berita Lainnya', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'has_more': false,
          'news': [_item('news-aaaaaaaaaaaaaaaaaaaaaaaa')],
        }),
        200,
      ),
    );
    addTearDown(mock.close);
    await tester.pumpWidget(
      MaterialApp(
        home: HomePlaceholderScreen(newsApiClient: NewsApiClient(client: mock)),
      ),
    );
    final homeVerticalScroll = find.descendant(
      of: find.byKey(const Key('home-page-scroll')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-news-see-all')),
      300,
      scrollable: homeVerticalScroll,
    );
    await tester.drag(
      find.byKey(const Key('home-page-scroll')),
      const Offset(0, -180),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('home-news-see-all')));
    await tester.tap(find.byKey(const Key('home-news-see-all')));
    await tester.pumpAndSettle();
    expect(find.text('Berita Terkini'), findsOneWidget);
    expect(find.text('DATA UJI news-aaaaaaaaaaaaaaaaaaaaaaaa'), findsOneWidget);
  });

  testWidgets('lists server pages and loads the next page', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    String? launchedUrl;
    const launcherChannel = MethodChannel('plugins.flutter.io/url_launcher');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcherChannel, (call) async {
          launchedUrl =
              (call.arguments as Map<Object?, Object?>)['url'] as String?;
          return true;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcherChannel, null),
    );
    final mock = MockClient((request) async {
      final page = request.url.queryParameters['page'];
      return http.Response(
        jsonEncode({
          'success': true,
          'has_more': page == '1',
          'news': [
            _item(
              page == '1'
                  ? 'news-aaaaaaaaaaaaaaaaaaaaaaaa'
                  : 'news-bbbbbbbbbbbbbbbbbbbbbbbb',
            ),
          ],
        }),
        200,
      );
    });
    addTearDown(mock.close);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.35)),
          child: NewsListScreen(apiClient: NewsApiClient(client: mock)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('news-list-refresh')), findsNothing);
    expect(
      find.text('Berita Terkini Bencana Banjir Sumatera Barat'),
      findsOneWidget,
    );
    expect(find.text('DATA UJI news-aaaaaaaaaaaaaaaaaaaaaaaa'), findsOneWidget);
    expect(find.text('Ringkasan DATA UJI'), findsOneWidget);
    expect(find.text('Sumber DATA UJI'), findsOneWidget);
    expect(find.text('3 November 2026 · 11.24 WIB'), findsOneWidget);
    expect(
      find.byKey(const Key('news-list-image-news-aaaaaaaaaaaaaaaaaaaaaaaa')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('news-list-card-0')));
    await tester.pumpAndSettle();
    expect(launchedUrl, 'https://source.example.test/article');
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const Key('news-list-load-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('news-list-load-more')));
    await tester.pumpAndSettle();
    expect(find.text('DATA UJI news-bbbbbbbbbbbbbbbbbbbbbbbb'), findsOneWidget);
  });
}
