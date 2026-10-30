import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/volunteer_program.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;

class VolunteerApiException implements Exception {
  const VolunteerApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
  });
  final String message;
  final int? statusCode;
  final Map<String, String> fieldErrors;
  @override
  String toString() => message;
}

class VolunteerRegistrationReceipt {
  const VolunteerRegistrationReceipt({required this.id, required this.status});

  final String id;
  final String status;
}

class VolunteerApiClient {
  VolunteerApiClient({this.client, String? baseUrl})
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
        uri.hasQuery ||
        uri.hasFragment ||
        (uri.path.isNotEmpty && uri.path != '/')) {
      throw const VolunteerApiException('Alamat API volunteer tidak valid.');
    }
    return uri;
  }

  Uri _url(String path) {
    final relative = Uri.parse(path);
    return _base().replace(
      path: relative.path,
      query: relative.hasQuery ? relative.query : null,
    );
  }

  Future<List<VolunteerProgram>> fetchPrograms() async {
    final data = await _request('GET', '/api/volunteer-programs.php');
    final rows = data['programs'];
    if (data['success'] != true || rows is! List) {
      throw const VolunteerApiException(
        'Respons program volunteer tidak valid.',
      );
    }
    try {
      return rows
          .map((row) => VolunteerProgram.fromJson(row, baseUri: _base()))
          .toList();
    } on FormatException {
      throw const VolunteerApiException(
        'Data program volunteer dari server tidak valid.',
      );
    }
  }

  Future<VolunteerProgram> fetchProgram(String id) async {
    final data = await _request(
      'GET',
      '/api/volunteer-programs/detail.php?id=${Uri.encodeQueryComponent(id)}',
    );
    if (data['success'] != true) {
      throw const VolunteerApiException('Program volunteer tidak tersedia.');
    }
    try {
      return VolunteerProgram.fromJson(data['program'], baseUri: _base());
    } on FormatException {
      throw const VolunteerApiException(
        'Data detail program volunteer tidak valid.',
      );
    }
  }

  Future<VolunteerRegistrationReceipt> submitRegistration({
    required String programId,
    required Map<String, String> fields,
    Map<String, ({String name, String mimeType, Uint8List bytes})> documents =
        const {},
  }) async {
    final requestClient = client ?? http.Client();
    try {
      final request = http.MultipartRequest(
        'POST',
        _url('/api/volunteer-registrations.php'),
      )..headers['Accept'] = 'application/json';
      request.fields.addAll({'program_id': programId, ...fields});
      for (final entry in documents.entries) {
        request.files.add(
          http.MultipartFile.fromBytes(
            entry.key,
            entry.value.bytes,
            filename: entry.value.name,
            contentType: MediaType.parse(entry.value.mimeType),
          ),
        );
      }
      final streamed = await requestClient
          .send(request)
          .timeout(const Duration(seconds: 40));
      final response = await http.Response.fromStream(streamed);
      final data = _decode(response.body);
      if (response.statusCode != 201 || data['success'] != true) {
        final errors = <String, String>{};
        if (data['errors'] is Map) {
          (data['errors'] as Map).forEach((key, value) {
            if (key is String && value is String) errors[key] = value;
          });
        }
        throw VolunteerApiException(
          data['message'] is String
              ? data['message'] as String
              : 'Pendaftaran belum dapat dikirim.',
          statusCode: response.statusCode,
          fieldErrors: errors,
        );
      }
      final registration = data['registration'];
      final id = registration is Map ? registration['id'] : null;
      final status = registration is Map ? registration['status'] : null;
      if (id is! String ||
          !RegExp(r'^vreg-[a-f0-9]{24}$').hasMatch(id) ||
          status != 'received') {
        throw const VolunteerApiException(
          'Server belum mengonfirmasi penyimpanan pendaftaran. Isian dan dokumen tetap tersedia; periksa daftar admin sebelum mencoba lagi.',
          statusCode: 201,
        );
      }
      return VolunteerRegistrationReceipt(id: id, status: status as String);
    } on http.ClientException {
      throw const VolunteerApiException(
        'Koneksi ke API gagal atau browser menolak akses lintas origin (CORS). Isian dan pilihan dokumen tetap tersedia; periksa server dan alamat API lalu coba lagi.',
      );
    } on TimeoutException {
      throw const VolunteerApiException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, Object?>? body,
  }) async {
    final requestClient = client ?? http.Client();
    try {
      final response = method == 'GET'
          ? await requestClient
                .get(_url(path), headers: const {'Accept': 'application/json'})
                .timeout(const Duration(seconds: 25))
          : await requestClient
                .post(
                  _url(path),
                  headers: const {
                    'Accept': 'application/json',
                    'Content-Type': 'application/json',
                  },
                  body: jsonEncode(body),
                )
                .timeout(const Duration(seconds: 25));
      final data = _decode(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final errors = <String, String>{};
        if (data['errors'] is Map) {
          (data['errors'] as Map).forEach((key, value) {
            if (key is String && value is String) errors[key] = value;
          });
        }
        throw VolunteerApiException(
          data['message'] is String
              ? data['message'] as String
              : 'Permintaan volunteer gagal.',
          statusCode: response.statusCode,
          fieldErrors: errors,
        );
      }
      return data;
    } on http.ClientException {
      throw const VolunteerApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi lalu coba lagi.',
      );
    } on TimeoutException {
      throw const VolunteerApiException(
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
      // Normalize malformed responses to the API client's stable error.
    }
    throw const VolunteerApiException('Respons server volunteer tidak valid.');
  }
}
