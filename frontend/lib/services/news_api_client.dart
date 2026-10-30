import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/news_article.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class NewsApiException implements Exception {
  const NewsApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class NewsApiClient {
  NewsApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;
  final http.Client? client;
  final String _baseUrl;

  Uri _endpoint(String path) {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.isAbsolute ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const NewsApiException('Alamat API berita tidak valid.');
    }
    final relative = Uri.parse(path);
    return base.replace(
      path: relative.path,
      query: relative.hasQuery ? relative.query : null,
    );
  }

  Uri get baseUri => _endpoint('/');

  Future<List<NewsArticle>> fetchPublished() async {
    return (await fetchPublishedPage(page: 1, perPage: 8)).articles;
  }

  Future<NewsPage> fetchPublishedPage({int page = 1, int perPage = 12}) async {
    final payload = await _get('/api/news.php?page=$page&per_page=$perPage');
    final rows = payload['news'];
    if (payload['success'] != true || rows is! List) {
      throw const NewsApiException(
        'Respons daftar berita tidak sesuai format.',
      );
    }
    try {
      final articles = rows
          .map((row) => NewsArticle.fromJson(row, baseUri: baseUri))
          .toList();
      return NewsPage(articles, payload['has_more'] == true ? page + 1 : null);
    } on FormatException {
      throw const NewsApiException('Data berita dari server tidak valid.');
    }
  }

  Future<Map<String, dynamic>> _get(String path) async {
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(_endpoint(path), headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));
      final payload = _decode(response.body);
      if (response.statusCode != 200) {
        final message = payload['message'];
        throw NewsApiException(
          message is String ? message : 'Berita gagal dimuat.',
          statusCode: response.statusCode,
        );
      }
      return payload;
    } on http.ClientException {
      throw const NewsApiException('Tidak dapat terhubung ke server berita.');
    } on TimeoutException {
      throw const NewsApiException('Server berita terlalu lama merespons.');
    } finally {
      if (client == null) requestClient.close();
    }
  }

  Map<String, dynamic> _decode(String body) {
    try {
      final value = jsonDecode(body);
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      // Raise one stable error for malformed server responses.
    }
    throw const NewsApiException('Respons server berita tidak valid.');
  }
}

class NewsPage {
  const NewsPage(this.articles, this.nextPage);
  final List<NewsArticle> articles;
  final int? nextPage;
  bool get hasMore => nextPage != null;
}
