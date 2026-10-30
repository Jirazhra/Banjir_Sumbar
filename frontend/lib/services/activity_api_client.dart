import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/activity_document.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class ActivityApiException implements Exception {
  const ActivityApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class ActivityApiClient {
  ActivityApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;
  final http.Client? client;
  final String _baseUrl;

  Uri _base() {
    final uri = Uri.tryParse(_baseUrl);
    if (uri == null ||
        !uri.isAbsolute ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.path.isNotEmpty && uri.path != '/') ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const ActivityApiException('Alamat API kegiatan tidak valid.');
    }
    return uri;
  }

  Future<List<ActivityDocument>> fetchPublished() async {
    final data = await _get(_base().replace(path: '/api/activities.php'));
    final rows = data['activities'];
    if (data['success'] != true || rows is! List) {
      throw const ActivityApiException(
        'Respons daftar kegiatan tidak sesuai format.',
      );
    }
    try {
      return rows
          .map((row) => ActivityDocument.fromJson(row, baseUri: _base()))
          .toList();
    } on FormatException {
      throw const ActivityApiException(
        'Data kegiatan dari server tidak valid.',
      );
    }
  }

  Future<ActivityDocument> fetchDetail(String id) async {
    final uri = _base().replace(
      path: '/api/activities/detail.php',
      queryParameters: {'id': id},
    );
    final data = await _get(uri);
    final row = data['activity'];
    if (data['success'] != true || row is! Map) {
      throw ActivityApiException(
        data['message'] is String
            ? data['message'] as String
            : 'Detail kegiatan tidak ditemukan.',
        statusCode: 404,
      );
    }
    try {
      return ActivityDocument.fromJson(row, baseUri: _base());
    } on FormatException {
      throw const ActivityApiException(
        'Detail kegiatan dari server tidak valid.',
      );
    }
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    final c = client ?? http.Client();
    try {
      final res = await c
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));
      Map<String, dynamic> data;
      try {
        final d = jsonDecode(res.body);
        if (d is! Map<String, dynamic>) throw const FormatException();
        data = d;
      } on FormatException {
        throw const ActivityApiException(
          'Respons server kegiatan tidak valid.',
        );
      }
      if (res.statusCode != 200) {
        throw ActivityApiException(
          data['message'] is String
              ? data['message'] as String
              : 'Kegiatan gagal dimuat.',
          statusCode: res.statusCode,
        );
      }
      return data;
    } on http.ClientException {
      throw const ActivityApiException(
        'Tidak dapat terhubung ke server kegiatan.',
      );
    } on TimeoutException {
      throw const ActivityApiException(
        'Server kegiatan terlalu lama merespons.',
      );
    } finally {
      if (client == null) c.close();
    }
  }
}
