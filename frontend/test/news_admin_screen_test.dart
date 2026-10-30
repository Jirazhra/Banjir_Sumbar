import 'package:banjir_sumbar/screens/admin_news_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:banjir_sumbar/services/report_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _NewsClient extends AdminAuthClient {
  _NewsClient({this.fail = false});
  final bool fail;
  int saves = 0;
  @override
  Future<String> createNews(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    saves++;
    if (fail) {
      throw const AdminAuthException(
        'Validasi berita gagal.',
        statusCode: 422,
        fieldErrors: {'article_url': 'URL artikel harus http atau https.'},
      );
    }
    return 'news-aaaaaaaaaaaaaaaaaaaaaaaa';
  }
}

Future<void> _scrollTo(WidgetTester tester, String key) async {
  await tester.scrollUntilVisible(
    find.byKey(Key(key)),
    250,
    scrollable: find.byType(Scrollable).first,
  );
}

void main() {
  testWidgets(
    'rejects non-http article links before sending and retains text',
    (tester) async {
      final client = _NewsClient();
      await tester.pumpWidget(
        MaterialApp(
          home: AdminNewsFormScreen(client: client, onSessionExpired: () {}),
        ),
      );
      await tester.enterText(
        find.byKey(const Key('admin-news-title')),
        'DATA UJI berita',
      );
      final titleController = tester
          .widget<TextFormField>(find.byKey(const Key('admin-news-title')))
          .controller!;
      await tester.enterText(
        find.byKey(const Key('admin-news-summary')),
        'Ringkasan DATA UJI',
      );
      await _scrollTo(tester, 'admin-news-image-url');
      await tester.enterText(
        find.byKey(const Key('admin-news-image-url')),
        'https://images.example.test/data-uji.png',
      );
      await _scrollTo(tester, 'admin-news-source');
      await tester.enterText(
        find.byKey(const Key('admin-news-source')),
        'DATA UJI sumber',
      );
      await _scrollTo(tester, 'admin-news-article-url');
      await tester.enterText(
        find.byKey(const Key('admin-news-article-url')),
        'javascript:alert(1)',
      );
      final articleUrlController = tester
          .widget<TextFormField>(
            find.byKey(const Key('admin-news-article-url')),
          )
          .controller!;
      await tester.scrollUntilVisible(
        find.byKey(const Key('admin-news-save')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('admin-news-save')));
      await tester.pumpAndSettle();
      expect(client.saves, 0);
      expect(
        find.text('URL artikel harus berupa URL http atau https yang valid.'),
        findsOneWidget,
      );
      expect(titleController.text, 'DATA UJI berita');
      expect(articleUrlController.text, 'javascript:alert(1)');
    },
  );

  testWidgets('shows server 422 beside URL and retains all entered fields', (
    tester,
  ) async {
    final client = _NewsClient(fail: true);
    await tester.pumpWidget(
      MaterialApp(
        home: AdminNewsFormScreen(client: client, onSessionExpired: () {}),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('admin-news-title')),
      'DATA UJI berita',
    );
    final titleController = tester
        .widget<TextFormField>(find.byKey(const Key('admin-news-title')))
        .controller!;
    await tester.enterText(
      find.byKey(const Key('admin-news-summary')),
      'Ringkasan DATA UJI',
    );
    final summaryController = tester
        .widget<TextFormField>(find.byKey(const Key('admin-news-summary')))
        .controller!;
    await _scrollTo(tester, 'admin-news-image-url');
    await tester.enterText(
      find.byKey(const Key('admin-news-image-url')),
      'https://images.example.test/data-uji.png',
    );
    await _scrollTo(tester, 'admin-news-source');
    await tester.enterText(
      find.byKey(const Key('admin-news-source')),
      'DATA UJI sumber',
    );
    final sourceController = tester
        .widget<TextFormField>(find.byKey(const Key('admin-news-source')))
        .controller!;
    await _scrollTo(tester, 'admin-news-article-url');
    await tester.enterText(
      find.byKey(const Key('admin-news-article-url')),
      'https://source.example.test/article',
    );
    final articleUrlController = tester
        .widget<TextFormField>(find.byKey(const Key('admin-news-article-url')))
        .controller!;
    await tester.scrollUntilVisible(
      find.byKey(const Key('admin-news-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('admin-news-save')));
    await tester.pumpAndSettle();
    expect(client.saves, 1);
    expect(find.text('URL artikel harus http atau https.'), findsOneWidget);
    expect(titleController.text, 'DATA UJI berita');
    expect(summaryController.text, 'Ringkasan DATA UJI');
    expect(sourceController.text, 'DATA UJI sumber');
    expect(articleUrlController.text, 'https://source.example.test/article');
  });
}
