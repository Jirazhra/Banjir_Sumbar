import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/evacuation_location.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class EvacuationLocationApiException implements Exception {
  const EvacuationLocationApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class EvacuationLocationApiClient {
  EvacuationLocationApiClient({this.client, String? baseUrl})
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
      throw const EvacuationLocationApiException(
        'Alamat API tidak valid. Periksa konfigurasi REPORTS_API_BASE_URL.',
      );
    }
    return base.replace(path: path, queryParameters: query);
  }

  Future<List<EvacuationLocation>> fetchLocations() async {
    final payload = await _get(_endpoint('/api/evacuation-locations.php'));
    final rows = payload['locations'];
    if (payload['success'] != true || rows is! List) {
      throw const EvacuationLocationApiException(
        'Respons daftar lokasi evakuasi tidak sesuai format.',
      );
    }
    try {
      return rows.map(EvacuationLocation.fromJson).toList();
    } on FormatException {
      throw const EvacuationLocationApiException(
        'Data lokasi evakuasi dari server tidak valid.',
      );
    }
  }

  Future<EvacuationLocation> fetchLocationDetail(String id) async {
    final payload = await _get(
      _endpoint('/api/evacuation-locations/detail.php', {'id': id}),
    );
    if (payload['success'] != true || payload['location'] is! Map) {
      throw const EvacuationLocationApiException(
        'Respons detail evakuasi tidak sesuai format.',
      );
    }
    try {
      final location = EvacuationLocation.fromJson(payload['location']);
      if (location.id != id) {
        throw const FormatException('ID lokasi tidak sesuai permintaan.');
      }
      return location;
    } on FormatException {
      throw const EvacuationLocationApiException(
        'Data detail evakuasi dari server tidak valid.',
      );
    }
  }

  Future<Map<String, dynamic>> _get(Uri endpoint) async {
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(endpoint, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 30));
      final payload = _decode(response.body);
      if (response.statusCode != 200) {
        final message = payload['message'];
        throw EvacuationLocationApiException(
          message is String ? message : 'Server gagal memuat lokasi evakuasi.',
          statusCode: response.statusCode,
        );
      }
      return payload;
    } on http.ClientException {
      throw const EvacuationLocationApiException(
        'Tidak dapat terhubung ke server lokasi evakuasi. Periksa koneksi atau CORS.',
      );
    } on TimeoutException {
      throw const EvacuationLocationApiException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }

  Map<String, dynamic> _decode(String body) {
    try {
      final value = jsonDecode(body);
      if (value is Map<String, dynamic>) return value;
    } on FormatException {
      // Replaced below with the stable public error.
    }
    throw const EvacuationLocationApiException('Respons server tidak valid.');
  }
}
