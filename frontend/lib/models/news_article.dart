class NewsArticle {
  const NewsArticle({
    required this.id,
    required this.title,
    required this.summary,
    required this.imageUrl,
    required this.sourceName,
    required this.articleUrl,
    required this.status,
    this.hasUploadedImage = false,
    this.publishedAt,
  });

  final String id;
  final String title;
  final String summary;
  final Uri imageUrl;
  final String sourceName;
  final Uri articleUrl;
  final String status;
  final bool hasUploadedImage;
  final String? publishedAt;

  bool get isPublished => status == 'published';

  factory NewsArticle.fromJson(Object? value, {Uri? baseUri}) {
    if (value is! Map ||
        value['id'] is! String ||
        value['title'] is! String ||
        value['summary'] is! String ||
        value['image_url'] is! String ||
        value['source_name'] is! String ||
        value['article_url'] is! String ||
        (value['published_at'] != null && value['published_at'] is! String) ||
        !['draft', 'published'].contains(value['status'])) {
      throw const FormatException('Format berita tidak valid.');
    }
    final rawImage = value['image_url'] as String;
    final resolvedImage = Uri.tryParse(rawImage)?.isAbsolute == true
        ? rawImage
        : baseUri?.resolve(rawImage).toString();
    final imageUrl = resolvedImage == null ? null : _webUrl(resolvedImage);
    final articleUrl = _webUrl(value['article_url'] as String);
    if (imageUrl == null || articleUrl == null) {
      throw const FormatException('URL berita tidak valid.');
    }
    return NewsArticle(
      id: value['id'] as String,
      title: value['title'] as String,
      summary: value['summary'] as String,
      imageUrl: imageUrl,
      sourceName: value['source_name'] as String,
      articleUrl: articleUrl,
      status: value['status'] as String,
      hasUploadedImage: rawImage.startsWith('/api/news-image.php?'),
      publishedAt: value['published_at'] as String?,
    );
  }

  Map<String, Object?> toApiJson() => {
    'title': title,
    'summary': summary,
    'image_url': imageUrl.toString(),
    'source_name': sourceName,
    'article_url': articleUrl.toString(),
    'status': status,
  };
}

Uri? _webUrl(String value) {
  final uri = Uri.tryParse(value.trim());
  if (uri == null ||
      !uri.isAbsolute ||
      !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
    return null;
  }
  return uri;
}
