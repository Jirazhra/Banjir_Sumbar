import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/admin_monitoring_station.dart';
import '../models/station_affected_area.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class MonitoringStationApiException implements Exception {
  const MonitoringStationApiException(this.message, {this.statusCode});
  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class MonitoringStationApiClient {
  MonitoringStationApiClient({this.client, String? baseUrl})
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
      throw const MonitoringStationApiException(
        'Alamat API tidak valid. Periksa konfigurasi REPORTS_API_BASE_URL.',
      );
    }
    return base.replace(path: path, queryParameters: query);
  }

  Future<List<AdminMonitoringStation>> fetchStations() async {
    final data = await _get(_endpoint('/api/stations.php'));
    final rows = data['stations'];
    if (data['success'] != true || rows is! List) {
      throw const MonitoringStationApiException(
        'Respons daftar pos tidak sesuai format.',
      );
    }
    try {
      return rows.map(AdminMonitoringStation.fromJson).toList();
    } on FormatException {
      throw const MonitoringStationApiException(
        'Data daftar pos dari server tidak valid.',
      );
    }
  }

  Future<AdminMonitoringStation> fetchStationDetail(String id) async {
    final data = await _get(_endpoint('/api/stations/detail.php', {'id': id}));
    if (data['success'] != true || data['station'] is! Map) {
      throw const MonitoringStationApiException(
        'Respons detail pos tidak sesuai format.',
      );
    }
    try {
      final station = AdminMonitoringStation.fromJson(data['station']);
      if (station.id != id) {
        throw const FormatException('ID detail pos tidak sesuai permintaan.');
      }
      return station;
    } on FormatException {
      throw const MonitoringStationApiException(
        'Data detail pos dari server tidak valid.',
      );
    }
  }

  Future<List<StationAffectedArea>> fetchAffectedAreas(String stationId) async {
    final data = await _get(
      _endpoint('/api/stations/affected-areas.php', {'station_id': stationId}),
    );
    final rows = data['areas'];
    if (data['success'] != true || rows is! List) {
      throw const MonitoringStationApiException(
        'Respons daerah terdampak tidak sesuai format.',
      );
    }
    try {
      return rows.map(StationAffectedArea.fromJson).toList();
    } on FormatException {
      throw const MonitoringStationApiException(
        'Data daerah terdampak dari server tidak valid.',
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
        throw MonitoringStationApiException(
          message is String ? message : 'Server gagal memuat data pos.',
          statusCode: response.statusCode,
        );
      }
      return payload;
    } on http.ClientException {
      throw const MonitoringStationApiException(
        'Tidak dapat terhubung ke server pos. Periksa koneksi atau CORS.',
      );
    } on TimeoutException {
      throw const MonitoringStationApiException(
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
      // Replaced below by the same safe message for malformed responses.
    }
    throw const MonitoringStationApiException(
      'Respons server pos tidak valid.',
    );
  }
}
