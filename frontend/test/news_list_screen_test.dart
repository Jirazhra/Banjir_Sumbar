import 'dart:convert';

import 'package:banjir_sumbar/screens/news_list_screen.dart';
import 'package:banjir_sumbar/screens/home_placeholder_screen.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:flutter/material.dart';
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
  'published_at': null,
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
        home: NewsListScreen(apiClient: NewsApiClient(client: mock)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('DATA UJI news-aaaaaaaaaaaaaaaaaaaaaaaa'), findsOneWidget);
    await tester.tap(find.byKey(const Key('news-list-load-more')));
    await tester.pumpAndSettle();
    expect(find.text('DATA UJI news-bbbbbbbbbbbbbbbbbbbbbbbb'), findsOneWidget);
  });
}
