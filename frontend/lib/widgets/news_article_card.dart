import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/news_article.dart';
import '../theme/app_theme.dart';

String? _formatPublishedAt(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  final wib = parsed.toUtc().add(const Duration(hours: 7));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final hour = wib.hour.toString().padLeft(2, '0');
  final minute = wib.minute.toString().padLeft(2, '0');
  return '${wib.day} ${months[wib.month - 1]} ${wib.year}, $hour.$minute WIB';
}

String? _formatListPublishedAt(String? value) {
  if (value == null || value.trim().isEmpty) return null;
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return null;
  final wib = parsed.toUtc().add(const Duration(hours: 7));
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final hour = wib.hour.toString().padLeft(2, '0');
  final minute = wib.minute.toString().padLeft(2, '0');
  return '${wib.day} ${months[wib.month - 1]} ${wib.year} · $hour.$minute WIB';
}

class NewsArticleCard extends StatelessWidget {
  const NewsArticleCard({
    super.key,
    required this.news,
    this.index = 0,
    this.width = 250,
    this.featured = false,
    this.featuredHeight = 190,
  });
  final NewsArticle news;
  final int index;
  final double width;
  final bool featured;
  final double featuredHeight;

  Future<void> _open(BuildContext context) async {
    try {
      final opened = await launchUrl(
        news.articleUrl,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_blank' : null,
      );
      if (!opened && context.mounted) _showCopyOption(context);
    } catch (_) {
      if (context.mounted) _showCopyOption(context);
    }
  }

  void _showCopyOption(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Artikel tidak dapat dibuka.'),
        action: SnackBarAction(
          label: 'Salin tautan',
          onPressed: () async {
            await Clipboard.setData(
              ClipboardData(text: news.articleUrl.toString()),
            );
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Tautan artikel disalin.')),
              );
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      featured ? _buildFeatured(context) : _buildStandard(context);

  Widget _buildFeatured(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    margin: const EdgeInsets.only(right: 12, bottom: 8),
    elevation: 4,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    child: InkWell(
      key: Key('home-news-$index'),
      onTap: () => _open(context),
      child: SizedBox(
        width: width,
        height: featuredHeight,
        child: Row(
          children: [
            SizedBox(
              width: width * .40,
              height: double.infinity,
              child: _newsImage(),
            ),
            Expanded(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1263AA), Color(0xFF073B70)],
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 10,
                      top: 10,
                      child: DecoratedBox(
                        decoration: const BoxDecoration(
                          color: Color(0x334F91C9),
                          shape: BoxShape.circle,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(8),
                          child: Icon(
                            Icons.open_in_new,
                            color: Colors.white,
                            size: 21,
                            semanticLabel: 'Buka berita asli',
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 16, 48, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.start,
                        children: [
                          Text(
                            news.title,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              height: 1.2,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Text(
                            [
                              news.sourceName,
                              _formatPublishedAt(news.publishedAt),
                            ].whereType<String>().join(' · '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFFF1F7FF),
                              fontSize: 13,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _newsImage() => Image.network(
    key: Key('featured-news-image-${news.id}'),
    news.imageUrl.toString(),
    fit: BoxFit.cover,
    semanticLabel: 'Foto berita: ${news.title}',
    loadingBuilder: (context, child, progress) => progress == null
        ? child
        : const ColoredBox(
            color: Color(0xFFE1EAF3),
            child: Center(
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
    errorBuilder: (context, error, stack) => const ColoredBox(
      color: Color(0xFFE1EAF3),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          size: 32,
          color: AppTheme.primary,
          semanticLabel: 'Gambar berita tidak tersedia',
        ),
      ),
    ),
  );

  Widget _buildStandard(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 16),
    elevation: 4,
    shadowColor: const Color(0x220B4F87),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(22),
      side: const BorderSide(color: Color(0xFFDCE8F3)),
    ),
    child: InkWell(
      key: Key('news-list-card-$index'),
      onTap: () => _open(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(
              key: Key('news-list-image-${news.id}'),
              news.imageUrl.toString(),
              fit: BoxFit.cover,
              semanticLabel: 'Foto berita: ${news.title}',
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const ColoredBox(
                      color: Color(0xFFE1EAF3),
                      child: Center(
                        child: SizedBox.square(
                          dimension: 26,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
              errorBuilder: (context, error, stack) => const ColoredBox(
                color: Color(0xFFE1EAF3),
                child: Center(
                  child: Icon(
                    Icons.image_not_supported_outlined,
                    size: 38,
                    color: AppTheme.primary,
                    semanticLabel: 'Gambar berita tidak tersedia',
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
            child: Text(
              news.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF123D66),
                fontSize: 18,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (news.summary.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 2),
              child: Text(
                news.summary,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF43586B),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Wrap(
              spacing: 16,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (news.sourceName.trim().isNotEmpty)
                  _footerItem(Icons.feed_outlined, news.sourceName),
                if (_formatListPublishedAt(news.publishedAt) case final date?)
                  _footerItem(Icons.calendar_month_outlined, date),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _footerItem(IconData icon, String text) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 520),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppTheme.primary),
        const SizedBox(width: 7),
        Flexible(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
