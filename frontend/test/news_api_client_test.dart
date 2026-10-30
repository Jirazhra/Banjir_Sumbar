import 'dart:convert';

import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _article({
  String articleUrl = 'https://source.example.test/article',
}) => {
  'id': 'news-aaaaaaaaaaaaaaaaaaaaaaaa',
  'title': 'DATA UJI Judul berita',
  'summary': 'DATA UJI ringkasan singkat',
  'image_url': 'https://source.example.test/manual-image.png',
  'source_name': 'DATA UJI Sumber',
  'article_url': articleUrl,
  'status': 'published',
  'published_at': '2026-10-26T10:00:00+07:00',
};

void main() {
  test('loads only public server articles with original source URL', () async {
    late http.Request request;
    final mock = MockClient((value) async {
      request = value;
      return http.Response(
        jsonEncode({
          'success': true,
          'news': [_article()],
        }),
        200,
      );
    });
    addTearDown(mock.close);
    final items = await NewsApiClient(client: mock).fetchPublished();
    expect(request.method, 'GET');
    expect(request.url.path, '/api/news.php');
    expect(
      items.single.articleUrl.toString(),
      'https://source.example.test/article',
    );
    expect(items.single.sourceName, 'DATA UJI Sumber');
  });

  test(
    'requests paginated published items and maps uploaded image URLs',
    () async {
      late http.Request request;
      final mock = MockClient((value) async {
        request = value;
        return http.Response(
          jsonEncode({
            'success': true,
            'has_more': true,
            'news': [
              {
                ..._article(),
                'image_url':
                    '/api/news-image.php?id=news-aaaaaaaaaaaaaaaaaaaaaaaa',
              },
            ],
          }),
          200,
        );
      });
      addTearDown(mock.close);
      final page = await NewsApiClient(
        client: mock,
        baseUrl: 'https://api.example.test',
      ).fetchPublishedPage(page: 2, perPage: 12);
      expect(request.url.queryParameters, {'page': '2', 'per_page': '12'});
      expect(page.hasMore, isTrue);
      expect(page.nextPage, 3);
      expect(
        page.articles.single.imageUrl.toString(),
        'https://api.example.test/api/news-image.php?id=news-aaaaaaaaaaaaaaaaaaaaaaaa',
      );
      expect(
        page.articles.single.articleUrl.toString(),
        'https://source.example.test/article',
      );
    },
  );

  test('rejects non-http article URLs from server payload', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'news': [_article(articleUrl: 'javascript:alert(1)')],
        }),
        200,
      ),
    );
    addTearDown(mock.close);
    await expectLater(
      NewsApiClient(client: mock).fetchPublished(),
      throwsA(isA<NewsApiException>()),
    );
  });

  test('preserves API failures as retryable errors', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Berita DATA UJI tidak tersedia.',
        }),
        500,
      ),
    );
    addTearDown(mock.close);
    await expectLater(
      NewsApiClient(client: mock).fetchPublished(),
      throwsA(
        isA<NewsApiException>().having(
          (error) => error.statusCode,
          'statusCode',
          500,
        ),
      ),
    );
  });
}
