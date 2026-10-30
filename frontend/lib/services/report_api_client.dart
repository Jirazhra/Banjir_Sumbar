import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/flood_report.dart';

const String reportsApiBaseUrl = String.fromEnvironment(
  'REPORTS_API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8001',
);

abstract interface class ReportSubmitter {
  Future<ReportSubmissionReceipt> sendReport({
    required String location,
    required String description,
    required Uint8List photoBytes,
    required String photoName,
    required DateTime occurredAt,
    double? floodDepthCm,
    double? latitude,
    double? longitude,
  });
}

class ReportSubmissionReceipt {
  const ReportSubmissionReceipt({required this.id, required this.status});

  final String id;
  final String status;
}

class ReportApiException implements Exception {
  const ReportApiException({
    required this.message,
    required this.statusCode,
    this.fieldErrors = const {},
  });

  final String message;
  final int statusCode;
  final Map<String, String> fieldErrors;

  @override
  String toString() => message;
}

class ReportTransportException implements Exception {
  const ReportTransportException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReportConfigurationException implements Exception {
  const ReportConfigurationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ReportApiClient implements ReportSubmitter {
  ReportApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;

  final http.Client? client;
  final String _baseUrl;

  Future<List<FloodReport>> fetchReports() async {
    late final Uri endpoint;
    try {
      final baseUri = Uri.parse(_baseUrl);
      if (!baseUri.isAbsolute ||
          !['http', 'https'].contains(baseUri.scheme) ||
          baseUri.host.isEmpty ||
          baseUri.userInfo.isNotEmpty ||
          (baseUri.path.isNotEmpty && baseUri.path != '/') ||
          baseUri.hasQuery ||
          baseUri.hasFragment) {
        throw const FormatException('Invalid API base URL.');
      }
      endpoint = baseUri.replace(path: '/api/reports.php');
    } on FormatException {
      throw const ReportConfigurationException(
        'Alamat API tidak valid. Periksa konfigurasi REPORTS_API_BASE_URL.',
      );
    }

    final safeOrigin = Uri(
      scheme: endpoint.scheme,
      host: endpoint.host,
      port: endpoint.hasPort ? endpoint.port : null,
    );
    _debugReportApi('GET $safeOrigin/api/reports.php');
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(endpoint)
          .timeout(const Duration(seconds: 30));
      _debugReportApi('HTTP ${response.statusCode} from /api/reports.php');
      final payload = _decodePayload(response.body);
      if (response.statusCode != 200) {
        throw ReportApiException(
          message:
              _stringValue(payload['message']) ??
              _fallbackMessage(response.statusCode),
          statusCode: response.statusCode,
        );
      }
      final rows = payload['reports'];
      if (payload['success'] != true || rows is! List) {
        throw const ReportApiException(
          message: 'Respons daftar laporan tidak sesuai format.',
          statusCode: 200,
        );
      }
      return rows.map((row) => parseReportApiRecord(row, endpoint)).toList();
    } on http.ClientException catch (error) {
      _debugReportApi(
        'Transport failure for GET /api/reports.php (${error.runtimeType}); check reachability and browser CORS.',
      );
      throw const ReportTransportException(
        'Daftar laporan tidak dapat dijangkau. Pastikan server aktif dan CORS diizinkan.',
      );
    } on TimeoutException {
      throw const ReportTransportException(
        'Server terlalu lama merespons daftar laporan.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }

  static FloodReport parseReportApiRecord(Object? value, Uri endpoint) {
    if (value is! Map) {
      throw const ReportApiException(
        message: 'Data laporan tidak valid.',
        statusCode: 200,
      );
    }
    String requiredString(String key) {
      final result = value[key];
      if (result is! String || result.isEmpty) {
        throw const ReportApiException(
          message: 'Data laporan tidak lengkap.',
          statusCode: 200,
        );
      }
      return result;
    }

    DateTime parseWib(String key) =>
        DateTime.parse(requiredString(key))
            .toUtc()
            .add(const Duration(hours: 7));
    final status = switch (requiredString('status')) {
      'menunggu' => FloodReportStatus.pending,
      'terverifikasi' => FloodReportStatus.verified,
      'ditolak' => FloodReportStatus.rejected,
      _ => throw const ReportApiException(
        message: 'Status laporan tidak dikenal.',
        statusCode: 200,
      ),
    };
    final photoUri = endpoint.resolve(requiredString('photo_url'));
    final depth = value['flood_depth_cm'];
    final latitude = _coordinateValue(value['latitude']);
    final longitude = _coordinateValue(value['longitude']);
    if ((latitude == null) != (longitude == null) ||
        (latitude != null &&
            (!latitude.isFinite || latitude < -90 || latitude > 90)) ||
        (longitude != null &&
            (!longitude.isFinite || longitude < -180 || longitude > 180))) {
      throw const ReportApiException(
        message: 'Koordinat laporan tidak valid.',
        statusCode: 200,
      );
    }
    return FloodReport(
      id: requiredString('id'),
      location: requiredString('location'),
      description: requiredString('description'),
      occurredAt: parseWib('occurred_at'),
      reportedAt: parseWib('reported_at'),
      status: status,
      isSimulation: false,
      floodDepthCm: depth == null ? null : (depth as num).toDouble(),
      photoUrl: photoUri.toString(),
      latitude: latitude,
      longitude: longitude,
    );
  }

  @override
  Future<ReportSubmissionReceipt> sendReport({
    required String location,
    required String description,
    required Uint8List photoBytes,
    required String photoName,
    required DateTime occurredAt,
    double? floodDepthCm,
    double? latitude,
    double? longitude,
  }) async {
    if ((latitude == null) != (longitude == null) ||
        (latitude != null &&
            (!latitude.isFinite || latitude < -90 || latitude > 90)) ||
        (longitude != null &&
            (!longitude.isFinite || longitude < -180 || longitude > 180))) {
      throw const ReportConfigurationException(
        'Koordinat laporan tidak valid.',
      );
    }
    late final Uri endpoint;
    try {
      final baseUri = Uri.parse(_baseUrl);
      if (!baseUri.isAbsolute ||
          !['http', 'https'].contains(baseUri.scheme) ||
          baseUri.host.isEmpty ||
          baseUri.userInfo.isNotEmpty ||
          (baseUri.path.isNotEmpty && baseUri.path != '/') ||
          baseUri.hasQuery ||
          baseUri.hasFragment) {
        throw const FormatException('Invalid API base URL.');
      }
      endpoint = baseUri.replace(path: '/api/reports.php');
    } on FormatException {
      throw const ReportConfigurationException(
        'Alamat API tidak valid. Periksa konfigurasi REPORTS_API_BASE_URL.',
      );
    }

    final safeOrigin = Uri(
      scheme: endpoint.scheme,
      host: endpoint.host,
      port: endpoint.hasPort ? endpoint.port : null,
    );
    _debugReportApi('POST $safeOrigin/api/reports.php');

    final request = http.MultipartRequest('POST', endpoint)
      ..fields['location'] = location.trim()
      ..fields['description'] = description.trim()
      ..fields['occurred_at'] = formatReportTimeForApi(occurredAt);

    if (floodDepthCm != null) {
      request.fields['flood_depth_cm'] = floodDepthCm.toString();
    }
    if (latitude != null && longitude != null) {
      request.fields['latitude'] = latitude.toString();
      request.fields['longitude'] = longitude.toString();
    }

    final safeName = photoName.replaceAll('\\', '/').split('/').last.trim();
    request.files.add(
      http.MultipartFile.fromBytes(
        'photo',
        photoBytes,
        filename: safeName.isEmpty ? 'report-photo' : safeName,
      ),
    );

    final requestClient = client ?? http.Client();
    try {
      final streamed = await requestClient
          .send(request)
          .timeout(const Duration(seconds: 60));
      final response = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 60));
      _debugReportApi('HTTP ${response.statusCode} from /api/reports.php');
      final payload = _decodePayload(response.body);

      final report = payload['report'];
      final id = report is Map ? _stringValue(report['id']) : null;
      final status = report is Map ? _stringValue(report['status']) : null;
      final hasValidReceipt =
          payload['success'] == true &&
          id != null &&
          RegExp(r'^report-[a-f0-9]{32}$').hasMatch(id) &&
          status == 'menunggu';

      // The API contract is HTTP 201. Some local PHP setups have historically
      // surfaced HTTP 200 for a completed request; accept that only when the
      // response explicitly carries the server-created ID and initial status.
      if (response.statusCode == 200 && hasValidReceipt) {
        return ReportSubmissionReceipt(id: id, status: status!);
      }
      if (response.statusCode != 201) {
        if (response.statusCode == 200) {
          throw const ReportApiException(
            message: 'Server tidak memberi tanda terima laporan yang valid. Jangan kirim ulang dulu; periksa daftar laporan atau tanyakan admin agar tidak membuat duplikat.',
            statusCode: 200,
          );
        }
        throw ReportApiException(
          message:
              _stringValue(payload['message']) ??
              _fallbackMessage(response.statusCode),
          statusCode: response.statusCode,
          fieldErrors: _fieldErrors(payload['errors']),
        );
      }

      if (!hasValidReceipt) {
        throw const ReportApiException(
          message: 'Respons server tidak membuktikan laporan berhasil dibuat. Periksa daftar laporan sebelum mencoba kembali.',
          statusCode: 201,
        );
      }
      return ReportSubmissionReceipt(id: id, status: status!);
    } on http.ClientException catch (error) {
      _debugReportApi(
        'Transport failure for /api/reports.php (${error.runtimeType}); check reachability and browser CORS.',
      );
      throw const ReportTransportException(
        'Tidak dapat menjangkau API. Pastikan server aktif; di Flutter Web, periksa CORS pada Console/Network browser. Isian tetap tersedia untuk dicoba lagi.',
      );
    } on TimeoutException {
      _debugReportApi('Request timed out for /api/reports.php.');
      throw const ReportTransportException(
        'Server tidak merespons dalam 60 detik. Isian tetap tersedia; periksa server lalu coba lagi.',
      );
    } finally {
      if (client == null) {
        requestClient.close();
      }
    }
  }

  static Map<String, dynamic> _decodePayload(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      return const {};
    }
  }

  static Map<String, String> _fieldErrors(Object? errors) {
    if (errors is! Map) return const {};
    return errors.map(
      (key, value) => MapEntry(key.toString(), value.toString()),
    );
  }

  static String? _stringValue(Object? value) =>
      value is String && value.isNotEmpty ? value : null;

  static String _fallbackMessage(int statusCode) => switch (statusCode) {
    413 => 'Ukuran permintaan terlalu besar. Foto maksimal 10 MB.',
    415 => 'Format permintaan tidak didukung.',
    >= 500 =>
      'Server sedang bermasalah. Isian tetap tersedia, silakan coba lagi.',
    _ =>
      'Laporan gagal dikirim (HTTP $statusCode). Periksa isian lalu coba lagi.',
  };
}

double? _coordinateValue(Object? value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? double.nan;
  return double.nan;
}

void _debugReportApi(String message) {
  assert(() {
    developer.log(message, name: 'banjir_sumbar.report_api');
    return true;
  }());
}

/// Form time picker values are shown as WIB; send those clock fields with the
/// explicit WIB offset instead of relying on the device's timezone setting.
String formatReportTimeForApi(DateTime value) {
  String twoDigits(int component) => component.toString().padLeft(2, '0');
  return '${value.year.toString().padLeft(4, '0')}'
      '-${twoDigits(value.month)}-${twoDigits(value.day)}'
      'T${twoDigits(value.hour)}:${twoDigits(value.minute)}:${twoDigits(value.second)}+07:00';
}
