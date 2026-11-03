import 'package:flutter/material.dart';

import '../models/news_article.dart';
import '../services/news_api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/news_article_card.dart';

class NewsListScreen extends StatefulWidget {
  const NewsListScreen({super.key, required this.apiClient});
  final NewsApiClient apiClient;
  @override
  State<NewsListScreen> createState() => _NewsListScreenState();
}

class _NewsListScreenState extends State<NewsListScreen> {
  final List<NewsArticle> _items = [];
  bool _loading = true, _loadingMore = false;
  String? _error;
  int? _nextPage;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final page = await widget.apiClient.fetchPublishedPage(
        page: more ? (_nextPage ?? 1) : 1,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(page.articles);
        _nextPage = page.nextPage;
        _loading = false;
        _loadingMore = false;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadingMore = false;
          _error = error is NewsApiException
              ? error.message
              : 'Berita gagal dimuat. Coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('news-list-back'),
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back),
        onPressed: () {
          if (Navigator.of(context).canPop()) Navigator.of(context).pop();
        },
      ),
      title: const Text('Berita Terkini'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFEAF5FF), Color(0xFFF7FBFF), Color(0xFFF2F8FD)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(child: _NewsSkyDecoration()),
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  key: const Key('news-list-scroll'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                  children: [
                    const _NewsSectionHeading(),
                    const SizedBox(height: 18),
                    if (_loading && _items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: CircularProgressIndicator(
                            key: Key('news-list-loading'),
                          ),
                        ),
                      )
                    else if (_error != null && _items.isEmpty)
                      _NewsLoadError(message: _error!, onRetry: _load)
                    else if (_items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(
                          child: Text(
                            'Belum ada berita yang diterbitkan.',
                            key: Key('news-list-empty'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    else ...[
                      for (var i = 0; i < _items.length; i++)
                        NewsArticleCard(
                          news: _items[i],
                          index: i,
                          width: double.infinity,
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_error!, textAlign: TextAlign.center),
                        ),
                      if (_nextPage != null)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: OutlinedButton(
                              key: const Key('news-list-load-more'),
                              onPressed: _loadingMore
                                  ? null
                                  : () => _load(more: true),
                              child: _loadingMore
                                  ? const SizedBox.square(
                                      dimension: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Muat lebih banyak'),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _NewsSectionHeading extends StatelessWidget {
  const _NewsSectionHeading();

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Padding(
        padding: EdgeInsets.only(top: 2),
        child: Icon(
          Icons.newspaper_outlined,
          color: AppTheme.primary,
          size: 25,
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Berita Terkini Bencana Banjir Sumatera Barat',
              key: Key('news-list-heading'),
              style: TextStyle(
                color: Color(0xFF123D66),
                fontSize: 21,
                height: 1.25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: 52,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

class _NewsLoadError extends StatelessWidget {
  const _NewsLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Column(
      children: [
        Text(message, textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton(onPressed: onRetry, child: const Text('Coba lagi')),
      ],
    ),
  );
}

class _NewsSkyDecoration extends StatelessWidget {
  const _NewsSkyDecoration();

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _NewsSkyPainter());
}

class _NewsSkyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final first = Path()
      ..moveTo(0, size.height * .72)
      ..cubicTo(
        size.width * .28,
        size.height * .66,
        size.width * .62,
        size.height * .84,
        size.width,
        size.height * .70,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(first, Paint()..color = const Color(0x1276B9EF));
    final second = Path()
      ..moveTo(0, size.height * .88)
      ..cubicTo(
        size.width * .31,
        size.height * .79,
        size.width * .68,
        size.height * .97,
        size.width,
        size.height * .83,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(second, Paint()..color = const Color(0x0D4F9BDD));
  }

  @override
  bool shouldRepaint(covariant _NewsSkyPainter oldDelegate) => false;
}
