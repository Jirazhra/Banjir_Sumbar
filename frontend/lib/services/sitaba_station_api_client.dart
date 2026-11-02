import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'report_api_client.dart' show reportsApiBaseUrl;
import '../models/sitaba_station.dart';

class SitabaStationApiException implements Exception {
  const SitabaStationApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

class SitabaStationApiClient {
  SitabaStationApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;

  final http.Client? client;
  final String _baseUrl;

  Future<SitabaStationsResponse> fetchStations() async {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.isAbsolute ||
        !const {'http', 'https'}.contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const SitabaStationApiException('Alamat API lokal tidak valid.');
    }
    final endpoint = base.replace(path: '/api/sitaba-water-level.php');
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(endpoint, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 15));
      final payload = jsonDecode(response.body);
      if (payload is! Map<String, dynamic>) {
        throw const SitabaStationApiException('Respons SITABA tidak valid.');
      }
      if (response.statusCode != 200) {
        final message = payload['message'];
        throw SitabaStationApiException(
          message is String ? message : 'Data SITABA belum dapat dimuat.',
        );
      }
      try {
        return SitabaStationsResponse.fromJson(payload);
      } on FormatException {
        throw const SitabaStationApiException(
          'Format data SITABA tidak valid.',
        );
      }
    } on http.ClientException {
      throw const SitabaStationApiException(
        'Tidak dapat terhubung ke backend lokal untuk data SITABA.',
      );
    } on TimeoutException {
      throw const SitabaStationApiException(
        'Backend SITABA terlalu lama merespons.',
      );
    } on FormatException {
      throw const SitabaStationApiException(
        'Respons backend SITABA bukan JSON valid.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }
}
