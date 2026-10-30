import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/alert_announcement.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class AlertApiException implements Exception {
  const AlertApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

class AlertApiClient {
  AlertApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;

  final http.Client? client;
  final String _baseUrl;

  Uri _endpoint(String path, [Map<String, String>? query]) {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.isAbsolute ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const AlertApiException('Alamat API peringatan tidak valid.');
    }
    return base.replace(path: path, queryParameters: query);
  }

  Future<List<AlertAnnouncement>> fetchPublished() async {
    final payload = await _get(_endpoint('/api/alerts.php'));
    final rows = payload['alerts'];
    if (payload['success'] != true || rows is! List) {
      throw const AlertApiException('Respons daftar peringatan tidak valid.');
    }
    try {
      return rows.map(AlertAnnouncement.fromJson).toList();
    } on FormatException {
      throw const AlertApiException('Data peringatan dari server tidak valid.');
    }
  }

  Future<AlertAnnouncement> fetchDetail(String id) async {
    final payload = await _get(_endpoint('/api/alerts/detail.php', {'id': id}));
    if (payload['success'] != true || payload['alert'] is! Map) {
      throw const AlertApiException('Respons detail peringatan tidak valid.');
    }
    try {
      final alert = AlertAnnouncement.fromJson(payload['alert']);
      if (alert.id != id || !alert.isPublished || !alert.isActive) {
        throw const FormatException('Peringatan tidak tersedia.');
      }
      return alert;
    } on FormatException {
      throw const AlertApiException('Data detail peringatan tidak valid.');
    }
  }

  Future<Map<String, dynamic>> _get(Uri endpoint) async {
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(endpoint, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));
      final value = jsonDecode(response.body);
      if (value is! Map<String, dynamic>) throw const FormatException();
      if (response.statusCode != 200) {
        throw AlertApiException(
          value['message'] is String
              ? value['message'] as String
              : 'Peringatan gagal dimuat.',
          statusCode: response.statusCode,
        );
      }
      return value;
    } on http.ClientException {
      throw const AlertApiException(
        'Tidak dapat terhubung ke server peringatan.',
      );
    } on TimeoutException {
      throw const AlertApiException(
        'Server peringatan terlalu lama merespons.',
      );
    } on FormatException {
      throw const AlertApiException('Respons server peringatan tidak valid.');
    } finally {
      if (client == null) requestClient.close();
    }
  }
}
