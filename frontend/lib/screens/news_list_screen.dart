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
      title: const Text('Berita Terkini'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('news-list-refresh'),
          tooltip: 'Muat ulang',
          onPressed: _loading || _loadingMore ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('news-list-loading')),
          )
        : _error != null && _items.isEmpty
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : _items.isEmpty
        ? const Center(
            child: Text(
              'Belum ada berita yang diterbitkan.',
              key: Key('news-list-empty'),
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (var i = 0; i < _items.length; i++)
                  NewsArticleCard(
                    news: _items[i],
                    index: i,
                    width: double.infinity,
                  ),
                if (_error != null) Text(_error!, textAlign: TextAlign.center),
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
            ),
          ),
  );
}
