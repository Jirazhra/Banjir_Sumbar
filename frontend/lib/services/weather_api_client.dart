import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/weather_forecast.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class WeatherApiException implements Exception {
  const WeatherApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class WeatherApiClient {
  WeatherApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? reportsApiBaseUrl;
  final http.Client _client;
  final String _baseUrl;

  Uri _uri(String path, [Map<String, String>? query]) {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.isAbsolute ||
        !{'http', 'https'}.contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const WeatherApiException(
        'Alamat API tidak valid. Periksa REPORTS_API_BASE_URL.',
      );
    }
    return base.replace(path: path, queryParameters: query);
  }

  Future<List<WeatherLocation>> fetchLocations({String? parentCode}) async {
    final response = await _get(
      _uri(
        '/api/weather-locations.php',
        parentCode == null ? null : {'parent_code': parentCode},
      ),
    );
    final raw = response['locations'];
    if (raw is! List) {
      throw const WeatherApiException('Daftar lokasi tidak valid.');
    }
    try {
      return raw
          .whereType<Map>()
          .map(
            (item) => WeatherLocation.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
    } on Object {
      throw const WeatherApiException('Daftar lokasi tidak valid.');
    }
  }

  Future<List<WeatherLocation>> fetchLocationHierarchy(String code) async {
    final response = await _get(
      _uri('/api/weather-locations.php', {'code': code}),
    );
    final raw = response['hierarchy'];
    if (raw is! List) {
      throw const WeatherApiException('Hierarki lokasi tidak valid.');
    }
    try {
      return raw
          .whereType<Map>()
          .map(
            (item) => WeatherLocation.fromJson(Map<String, dynamic>.from(item)),
          )
          .toList();
    } on Object {
      throw const WeatherApiException('Hierarki lokasi tidak valid.');
    }
  }

  Future<WeatherForecastResponse> fetchForecast(String code) async {
    final json = await _get(_uri('/api/weather-forecast.php', {'code': code}));
    try {
      return WeatherForecastResponse.fromJson(json);
    } on Object {
      throw const WeatherApiException('Respons prakiraan cuaca tidak valid.');
    }
  }

  Future<Map<String, dynamic>> _get(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw const WeatherApiException('Respons API cuaca tidak valid.');
      }
      if (response.statusCode < 200 ||
          response.statusCode >= 300 ||
          decoded['success'] != true) {
        throw WeatherApiException(
          decoded['message'] as String? ?? 'Prakiraan cuaca belum tersedia.',
        );
      }
      return decoded;
    } on TimeoutException {
      throw const WeatherApiException('Permintaan cuaca melewati batas waktu.');
    } on FormatException {
      throw const WeatherApiException('Respons API cuaca tidak valid.');
    } on WeatherApiException {
      rethrow;
    } on Object {
      throw const WeatherApiException(
        'Tidak dapat terhubung ke layanan cuaca.',
      );
    }
  }
}
