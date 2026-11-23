import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/ai_river_watch_reading.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class AiRiverWatchApiException implements Exception {
  const AiRiverWatchApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class AiRiverWatchApiClient {
  AiRiverWatchApiClient({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl ?? reportsApiBaseUrl;

  final http.Client _client;
  final String _baseUrl;

  Future<AiRiverWatchSnapshot> fetchSnapshot({int limit = 20}) async {
    late final Uri uri;
    try {
      final base = Uri.parse(_baseUrl);
      if (!base.isAbsolute ||
          !{'http', 'https'}.contains(base.scheme) ||
          base.host.isEmpty ||
          base.userInfo.isNotEmpty ||
          (base.path.isNotEmpty && base.path != '/') ||
          base.hasQuery ||
          base.hasFragment) {
        throw const FormatException();
      }
      uri = base.replace(
        path: '/api/ai-river-watch.php',
        queryParameters: {'device_id': 'prototype-01', 'limit': '$limit'},
      );
    } on FormatException {
      throw const AiRiverWatchApiException(
        'Alamat backend tidak valid. Periksa REPORTS_API_BASE_URL.',
      );
    }

    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const AiRiverWatchApiException('Respons AI River Watch tidak valid.');
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded['success'] != true) {
        throw AiRiverWatchApiException(
          decoded['message'] as String? ?? 'Data pemantauan belum tersedia.',
        );
      }
      return AiRiverWatchSnapshot.fromJson(decoded);
    } on TimeoutException {
      throw const AiRiverWatchApiException('Koneksi backend melewati batas waktu.');
    } on FormatException {
      throw const AiRiverWatchApiException('Format data backend tidak valid.');
    } on AiRiverWatchApiException {
      rethrow;
    } on Object {
      throw const AiRiverWatchApiException(
        'Tidak dapat terhubung ke backend AI River Watch.',
      );
    }
  }
}
