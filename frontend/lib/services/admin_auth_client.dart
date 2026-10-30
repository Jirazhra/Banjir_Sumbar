import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import 'report_photo_picker.dart';

import '../models/flood_report.dart';
import '../models/admin_monitoring_station.dart';
import '../models/station_affected_area.dart';
import '../models/alert_announcement.dart';
import '../models/evacuation_location.dart';
import '../models/news_article.dart';
import '../models/activity_document.dart';
import '../models/donation_campaign.dart';
import '../models/volunteer_program.dart';
import 'evacuation_geocoding_service.dart';
import 'report_api_client.dart'
    show ReportApiClient, ReportApiException, reportsApiBaseUrl;

class AdminProfile {
  const AdminProfile({
    required this.id,
    required this.email,
    required this.displayName,
  });

  final int id;
  final String email;
  final String displayName;

  factory AdminProfile.fromJson(Object? value) {
    if (value is! Map ||
        value['id'] is! num ||
        value['email'] is! String ||
        value['display_name'] is! String) {
      throw const AdminAuthException('Respons autentikasi tidak valid.');
    }
    return AdminProfile(
      id: (value['id'] as num).toInt(),
      email: value['email'] as String,
      displayName: value['display_name'] as String,
    );
  }
}

class AdminAuthException implements Exception {
  const AdminAuthException(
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

class AdminAuthClient implements EvacuationGeocodingService {
  AdminAuthClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;

  static final instance = AdminAuthClient();
  final http.Client? client;
  final String _baseUrl;
  String? _token;
  AdminProfile? profile;

  bool get hasToken => _token != null;
  Map<String, String> get authHeaders =>
      _token == null ? const {} : {'Authorization': 'Bearer $_token'};

  Uri _endpoint(String filename) {
    return _baseUri().replace(path: '/api/admin/$filename');
  }

  Uri _publicEndpoint(String path) => _baseUri().replace(path: '/$path');

  Uri _baseUri() {
    final base = Uri.tryParse(_baseUrl);
    if (base == null ||
        !base.isAbsolute ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        (base.path.isNotEmpty && base.path != '/') ||
        base.hasQuery ||
        base.hasFragment) {
      throw const AdminAuthException('Alamat API admin tidak valid.');
    }
    return base;
  }

  Future<AdminProfile> login({
    required String email,
    required String password,
  }) async {
    final payload = await _send(
      'POST',
      'login.php',
      body: {'email': email.trim(), 'password': password},
    );
    final data = _map(payload);
    final token = data['access_token'];
    if (data['success'] != true ||
        token is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(token)) {
      throw const AdminAuthException('Respons login tidak valid.');
    }
    _token = token;
    profile = AdminProfile.fromJson(data['admin']);
    return profile!;
  }

  Future<AdminProfile> currentAdmin() async {
    if (_token == null) {
      throw const AdminAuthException(
        'Sesi admin tidak tersedia. Silakan login kembali.',
        statusCode: 401,
      );
    }
    final data = _map(await _send('GET', 'me.php', authenticated: true));
    if (data['success'] != true) {
      throw const AdminAuthException(
        'Sesi admin tidak valid.',
        statusCode: 401,
      );
    }
    profile = AdminProfile.fromJson(data['admin']);
    return profile!;
  }

  Future<void> logout() async {
    if (_token == null) return;
    await _send('POST', 'logout.php', authenticated: true);
    _token = null;
    profile = null;
  }

  Future<List<FloodReport>> fetchReports() async {
    final endpoint = _endpoint('reports.php');
    final data = await _send('GET', 'reports.php', authenticated: true);
    final rows = data['reports'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar laporan admin tidak valid.',
      );
    }
    try {
      return rows
          .map((row) => ReportApiClient.parseReportApiRecord(row, endpoint))
          .toList();
    } on ReportApiException {
      throw const AdminAuthException('Data laporan admin tidak valid.');
    }
  }

  Future<void> updateReportStatus({
    required String reportId,
    required String status,
    String? rejectionReason,
  }) async {
    final data = await _send(
      'POST',
      'reports/status.php',
      authenticated: true,
      body: {
        'report_id': reportId,
        'status': status,
        'rejection_reason': rejectionReason,
      },
    );
    final report = data['report'];
    if (data['success'] != true ||
        report is! Map ||
        report['id'] != reportId ||
        report['status'] != status) {
      throw const AdminAuthException('Respons perubahan status tidak valid.');
    }
  }

  Future<List<AdminMonitoringStation>> fetchStations() async {
    await currentAdmin();
    final data = await _sendEndpoint(
      'GET',
      _publicEndpoint('api/stations.php'),
    );
    final rows = data['stations'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException('Respons daftar pos tidak valid.');
    }
    try {
      return rows.map(AdminMonitoringStation.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException('Data pos dari server tidak valid.');
    }
  }

  Future<AdminMonitoringStation> fetchStationDetail(String id) async {
    await currentAdmin();
    final endpoint = _publicEndpoint('api/stations/detail.php')
        .replace(queryParameters: {'id': id});
    final data = await _sendEndpoint('GET', endpoint);
    if (data['success'] != true || data['station'] is! Map) {
      throw const AdminAuthException('Respons detail pos tidak valid.');
    }
    try {
      return AdminMonitoringStation.fromJson(data['station']);
    } on FormatException {
      throw const AdminAuthException('Detail pos dari server tidak valid.');
    }
  }

  Future<String> createStation(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'stations.php',
      authenticated: true,
      body: payload,
    );
    final station = data['station'];
    if (data['success'] != true ||
        station is! Map ||
        station['id'] is! String) {
      throw const AdminAuthException('Respons penyimpanan pos tidak valid.');
    }
    return station['id'] as String;
  }

  Future<void> updateStation(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'stations/update.php',
      authenticated: true,
      body: payload,
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Respons perubahan pos tidak valid.');
    }
  }

  Future<List<StationAffectedArea>> fetchStationAffectedAreas(
    String stationId,
  ) async {
    await currentAdmin();
    final endpoint = _publicEndpoint('api/admin/station-affected-areas.php')
        .replace(queryParameters: {'station_id': stationId});
    final data = await _sendEndpoint('GET', endpoint, authenticated: true);
    final rows = data['areas'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException('Respons daerah terdampak tidak valid.');
    }
    try {
      return rows.map(StationAffectedArea.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException('Data daerah terdampak tidak valid.');
    }
  }

  Future<void> saveStationAffectedArea({
    required String stationId,
    required String areaName,
    required String conditionDescription,
    required String sourceName,
    int? id,
  }) async {
    final editing = id != null;
    final data = await _send(
      'POST',
      editing
          ? 'station-affected-areas/update.php'
          : 'station-affected-areas.php',
      authenticated: true,
      body: {
        if (editing) 'id': id,
        'station_id': stationId,
        'area_name': areaName,
        'condition_description': conditionDescription,
        'source_name': sourceName,
      },
    );
    if (data['success'] != true || data['area'] is! Map) {
      throw const AdminAuthException(
        'Respons penyimpanan daerah terdampak tidak valid.',
      );
    }
  }

  Future<List<AlertAnnouncement>> fetchAdminAlerts() async {
    final data = await _send('GET', 'alerts.php', authenticated: true);
    final rows = data['alerts'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException('Respons daftar peringatan tidak valid.');
    }
    try {
      return rows.map(AlertAnnouncement.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException(
        'Data peringatan dari server tidak valid.',
      );
    }
  }

  Future<String> createAlert(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'alerts.php',
      authenticated: true,
      body: payload,
    );
    final alert = data['alert'];
    if (data['success'] != true || alert is! Map || alert['id'] is! String) {
      throw const AdminAuthException(
        'Respons penyimpanan peringatan tidak valid.',
      );
    }
    return alert['id'] as String;
  }

  Future<void> updateAlert(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'alerts/update.php',
      authenticated: true,
      body: payload,
    );
    if (data['success'] != true || data['alert'] is! Map) {
      throw const AdminAuthException(
        'Respons perubahan peringatan tidak valid.',
      );
    }
  }

  Future<void> recordWaterLevel({
    required String stationId,
    required double valueCm,
    required String measuredAt,
    required String sourceName,
    required bool isTraining,
    int? correctionOfId,
    String? correctionReason,
  }) async {
    final data = await _send(
      'POST',
      'water-level-measurements.php',
      authenticated: true,
      body: {
        'station_id': stationId,
        'value_cm': valueCm,
        'measured_at': measuredAt,
        'source_name': sourceName,
        'is_training': isTraining,
        'correction_of_id': ?correctionOfId,
        'correction_reason': ?correctionReason,
      },
    );
    if (data['success'] != true || data['measurement'] is! Map) {
      throw const AdminAuthException(
        'Respons pencatatan tinggi muka air tidak valid.',
      );
    }
  }

  Future<void> recordRainfall({
    required String stationId,
    required double valueMm,
    required String measuredAt,
    required String periodStart,
    required String periodEnd,
    required String sourceName,
    required bool isTraining,
    int? correctionOfId,
    String? correctionReason,
  }) async {
    final data = await _send(
      'POST',
      'rainfall-measurements.php',
      authenticated: true,
      body: {
        'station_id': stationId,
        'value_mm': valueMm,
        'measured_at': measuredAt,
        'period_start': periodStart,
        'period_end': periodEnd,
        'source_name': sourceName,
        'is_training': isTraining,
        'correction_of_id': ?correctionOfId,
        'correction_reason': ?correctionReason,
      },
    );
    if (data['success'] != true || data['measurement'] is! Map) {
      throw const AdminAuthException(
        'Respons pencatatan curah hujan tidak valid.',
      );
    }
  }

  Future<List<EvacuationLocation>> fetchEvacuationLocations() async {
    await currentAdmin();
    final data = await _send(
      'GET',
      'evacuation-locations.php',
      authenticated: true,
    );
    final rows = data['locations'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar evakuasi admin tidak valid.',
      );
    }
    try {
      return rows.map(EvacuationLocation.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException(
        'Data lokasi evakuasi dari server tidak valid.',
      );
    }
  }

  Future<String> createEvacuationLocation(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'evacuation-locations.php',
      authenticated: true,
      body: payload,
    );
    final location = data['location'];
    if (data['success'] != true ||
        location is! Map ||
        location['id'] is! String) {
      throw const AdminAuthException(
        'Respons penyimpanan lokasi evakuasi tidak valid.',
      );
    }
    return location['id'] as String;
  }

  Future<void> updateEvacuationLocation(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'evacuation-locations/update.php',
      authenticated: true,
      body: payload,
    );
    if (data['success'] != true) {
      throw const AdminAuthException(
        'Respons perubahan lokasi evakuasi tidak valid.',
      );
    }
  }

  @override
  Future<List<EvacuationPlaceMatch>> search(String query) async {
    final data = await _send(
      'POST',
      'evacuation-geocoding.php',
      authenticated: true,
      body: {'operation': 'search', 'query': query},
    );
    final rows = data['results'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException('Respons pencarian tempat tidak valid.');
    }
    try {
      return rows.map(EvacuationPlaceMatch.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException(
        'Data hasil pencarian tempat tidak valid.',
      );
    }
  }

  @override
  Future<String> reverse(LatLng point) async {
    final data = await _send(
      'POST',
      'evacuation-geocoding.php',
      authenticated: true,
      body: {
        'operation': 'reverse',
        'latitude': point.latitude,
        'longitude': point.longitude,
      },
    );
    if (data['success'] != true || data['address'] is! String) {
      throw const AdminAuthException('Alamat untuk titik ini belum tersedia.');
    }
    return data['address'] as String;
  }

  Future<List<NewsArticle>> fetchAdminNews() async {
    await currentAdmin();
    final data = await _send('GET', 'news.php', authenticated: true);
    final rows = data['news'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar berita admin tidak valid.',
      );
    }
    try {
      return rows
          .map((row) => NewsArticle.fromJson(row, baseUri: _baseUri()))
          .toList();
    } on FormatException {
      throw const AdminAuthException('Data berita dari server tidak valid.');
    }
  }

  Future<String> createNews(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'news.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    final news = data['news'];
    if (data['success'] != true || news is! Map || news['id'] is! String) {
      throw const AdminAuthException('Respons penyimpanan berita tidak valid.');
    }
    return news['id'] as String;
  }

  Future<void> updateNews(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'news/update.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Respons perubahan berita tidak valid.');
    }
  }

  Future<List<ActivityDocument>> fetchAdminActivities() async {
    await currentAdmin();
    final data = await _send('GET', 'activities.php', authenticated: true);
    final rows = data['activities'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar kegiatan admin tidak valid.',
      );
    }
    try {
      return rows
          .map((row) => ActivityDocument.fromJson(row, baseUri: _baseUri()))
          .toList();
    } on FormatException {
      throw const AdminAuthException('Data kegiatan admin tidak valid.');
    }
  }

  Future<String> createActivity(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'activities.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    final activity = data['activity'];
    if (data['success'] != true ||
        activity is! Map ||
        activity['id'] is! String) {
      throw const AdminAuthException(
        'Respons penyimpanan kegiatan tidak valid.',
      );
    }
    return activity['id'] as String;
  }

  Future<void> updateActivity(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'activities/update.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Respons perubahan kegiatan tidak valid.');
    }
  }

  Future<List<DonationCampaign>> fetchAdminDonationCampaigns() async {
    await currentAdmin();
    final data = await _send(
      'GET',
      'donation-campaigns.php',
      authenticated: true,
    );
    final rows = data['campaigns'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar kampanye donasi tidak valid.',
      );
    }
    try {
      return rows
          .map((r) => DonationCampaign.fromJson(r, baseUri: _baseUri()))
          .toList();
    } on FormatException {
      throw const AdminAuthException('Data kampanye donasi tidak valid.');
    }
  }

  Future<String> createDonationCampaign(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'donation-campaigns.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    final row = data['campaign'];
    if (data['success'] != true || row is! Map || row['id'] is! String) {
      throw const AdminAuthException('Kampanye donasi gagal disimpan.');
    }
    return row['id'] as String;
  }

  Future<void> updateDonationCampaign(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'donation-campaigns/update.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Kampanye donasi gagal diperbarui.');
    }
  }

  Future<DonationPaymentAccount?> fetchDonationPaymentConfig() async {
    await currentAdmin();
    final data = await _send(
      'GET',
      'donation-payment-config.php',
      authenticated: true,
    );
    if (data['success'] != true) {
      throw const AdminAuthException(
        'Konfigurasi rekening donasi tidak valid.',
      );
    }
    final row = data['payment_account'];
    return row == null ? null : DonationPaymentAccount.fromJson(row);
  }

  Future<void> saveDonationPaymentConfig(Map<String, Object?> payload) async {
    final data = await _send(
      'POST',
      'donation-payment-config.php',
      authenticated: true,
      body: payload,
    );
    if (data['success'] != true) {
      throw const AdminAuthException(
        'Konfigurasi rekening donasi gagal disimpan.',
      );
    }
  }

  Future<List<DonationConfirmation>> fetchDonationConfirmations() async {
    await currentAdmin();
    final data = await _send('GET', 'donations.php', authenticated: true);
    final rows = data['donations'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar konfirmasi donasi tidak valid.',
      );
    }
    try {
      return rows
          .map((r) => DonationConfirmation.fromJson(r, baseUri: _baseUri()))
          .toList();
    } on FormatException {
      throw const AdminAuthException('Data konfirmasi donasi tidak valid.');
    }
  }

  Future<void> reviewDonation({
    required String id,
    required String action,
    String reason = '',
  }) async {
    final data = await _send(
      'POST',
      'donations/review.php',
      authenticated: true,
      body: {'id': id, 'action': action, 'reason': reason},
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Pemeriksaan donasi gagal.');
    }
  }

  Future<List<VolunteerProgram>> fetchAdminVolunteerPrograms() async {
    await currentAdmin();
    final data = await _send(
      'GET',
      'volunteer-programs.php',
      authenticated: true,
    );
    final rows = data['programs'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar program volunteer tidak valid.',
      );
    }
    try {
      return rows
          .map((row) => VolunteerProgram.fromJson(row, baseUri: _baseUri()))
          .toList();
    } on FormatException {
      throw const AdminAuthException('Data program volunteer tidak valid.');
    }
  }

  Future<String> createVolunteerProgram(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'volunteer-programs.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    final program = data['program'];
    if (data['success'] != true ||
        program is! Map ||
        program['id'] is! String) {
      throw const AdminAuthException('Program volunteer gagal disimpan.');
    }
    return program['id'] as String;
  }

  Future<void> updateVolunteerProgram(
    Map<String, Object?> payload, {
    ReportPhotoSelection? image,
  }) async {
    final data = await _send(
      'POST',
      'volunteer-programs/update.php',
      authenticated: true,
      body: payload,
      image: image,
    );
    if (data['success'] != true) {
      throw const AdminAuthException('Program volunteer gagal diperbarui.');
    }
  }

  Future<List<VolunteerRegistration>> fetchVolunteerRegistrations() async {
    await currentAdmin();
    final data = await _sendEndpoint(
      'GET',
      _publicEndpoint('api/admin/volunteer-registrations.php'),
      authenticated: true,
    );
    final rows = data['registrations'];
    if (data['success'] != true || rows is! List) {
      throw const AdminAuthException(
        'Respons daftar pendaftar volunteer tidak valid.',
      );
    }
    try {
      return rows.map(VolunteerRegistration.fromJson).toList();
    } on FormatException {
      throw const AdminAuthException('Data pendaftar volunteer tidak valid.');
    }
  }

  Future<VolunteerRegistration> fetchVolunteerRegistration(String id) async {
    final endpoint = _baseUri().replace(
      path: '/api/admin/volunteer-registrations.php',
      queryParameters: {'id': id},
    );
    final data = await _sendEndpoint('GET', endpoint, authenticated: true);
    if (data['success'] != true) {
      throw const AdminAuthException('Detail pendaftar tidak tersedia.');
    }
    try {
      final rawRegistration = data['registration'];
      if (rawRegistration is! Map) {
        throw const FormatException('Data pendaftar tidak valid.');
      }
      return VolunteerRegistration.fromJson({
        ...Map<String, dynamic>.from(rawRegistration),
        'status_history': data['status_history'] ?? const [],
        'documents': data['documents'] ?? const [],
      });
    } on FormatException {
      throw const AdminAuthException('Data detail pendaftar tidak valid.');
    }
  }

  Future<void> updateVolunteerRegistrationStatus({
    required String id,
    required String status,
    String reason = '',
    bool confirmFinalChange = false,
  }) async {
    final data = await _send(
      'POST',
      'volunteer-registrations.php',
      authenticated: true,
      body: {
        'id': id,
        'status': status,
        'reason': reason,
        'confirm_final_change': confirmFinalChange,
      },
    );
    if (data['success'] != true || data['status'] != status) {
      throw const AdminAuthException('Status pendaftar gagal diperbarui.');
    }
  }

  Future<({Uint8List bytes, String mimeType})> fetchVolunteerDocument(
    String id,
  ) async {
    if (_token == null) {
      throw const AdminAuthException(
        'Sesi admin tidak tersedia. Silakan login kembali.',
        statusCode: 401,
      );
    }
    final uri = _baseUri().replace(
      path: '/api/admin/volunteer-documents.php',
      queryParameters: {'id': id},
    );
    final requestClient = client ?? http.Client();
    try {
      final response = await requestClient
          .get(
            uri,
            headers: {
              'Accept': 'application/pdf, image/jpeg, image/png',
              ...authHeaders,
            },
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401) {
          _token = null;
          profile = null;
        }
        final message = switch (response.statusCode) {
          401 => 'Sesi admin berakhir atau tidak valid. Silakan login kembali.',
          403 => 'Akun admin tidak memiliki kewenangan mengelola Volunteer.',
          404 => 'Dokumen tidak ditemukan atau sudah tidak tersedia.',
          >= 500 => 'Server gagal membaca dokumen Volunteer. Coba lagi.',
          _ => 'Permintaan dokumen ditolak (HTTP ${response.statusCode}).',
        };
        throw AdminAuthException(
          message,
          statusCode: response.statusCode,
        );
      }
      final mimeType =
          response.headers['content-type']?.split(';').first.toLowerCase() ??
          'application/octet-stream';
      if (!const {
            'application/pdf',
            'image/jpeg',
            'image/png',
          }.contains(mimeType) ||
          response.bodyBytes.isEmpty) {
        throw const AdminAuthException(
          'Server mengembalikan dokumen dengan format yang tidak valid.',
        );
      }
      return (
        bytes: response.bodyBytes,
        mimeType: mimeType,
      );
    } on http.ClientException {
      throw const AdminAuthException(
        'Browser gagal mengirim permintaan dokumen (jaringan atau CORS). Periksa koneksi dan izin CORS server.',
      );
    } on TimeoutException {
      throw const AdminAuthException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String filename, {
    Map<String, Object?>? body,
    bool authenticated = false,
    ReportPhotoSelection? image,
  }) async {
    return _sendEndpoint(
      method,
      _endpoint(filename),
      body: body,
      authenticated: authenticated,
      image: image,
    );
  }

  Future<Map<String, dynamic>> _sendEndpoint(
    String method,
    Uri endpoint, {
    Map<String, Object?>? body,
    bool authenticated = false,
    ReportPhotoSelection? image,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null && image == null) {
      headers['Content-Type'] = 'application/json';
    }
    if (authenticated && _token != null) {
      headers['Authorization'] = 'Bearer $_token';
    }
    _adminDebug('$method ${endpoint.origin}${endpoint.path}');
    final requestClient = client ?? http.Client();
    try {
      final http.BaseRequest request;
      if (image != null) {
        final multipart = http.MultipartRequest(method, endpoint)
          ..headers.addAll(headers);
        body?.forEach((key, value) {
          if (value != null) multipart.fields[key] = value.toString();
        });
        multipart.files.add(
          http.MultipartFile.fromBytes(
            'image',
            image.bytes,
            filename: image.name,
          ),
        );
        request = multipart;
      } else {
        final jsonRequest = http.Request(method, endpoint)
          ..headers.addAll(headers);
        if (body != null) jsonRequest.body = jsonEncode(body);
        request = jsonRequest;
      }
      final streamed = await requestClient
          .send(request)
          .timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 30));
      _adminDebug('HTTP ${response.statusCode} from ${endpoint.path}');
      final data = _map(response.body);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        if (response.statusCode == 401 && authenticated) {
          _token = null;
          profile = null;
        }
        final message = data['message'];
        final rawErrors = data['errors'];
        final fieldErrors = <String, String>{};
        if (rawErrors is Map) {
          for (final entry in rawErrors.entries) {
            if (entry.key is String && entry.value is String) {
              fieldErrors[entry.key as String] = entry.value as String;
            }
          }
        }
        throw AdminAuthException(
          message is String
              ? message
              : 'Permintaan autentikasi gagal (HTTP ${response.statusCode}).',
          statusCode: response.statusCode,
          fieldErrors: fieldErrors,
        );
      }
      return data;
    } on http.ClientException catch (error) {
      _adminDebug(
        'Transport failure for ${endpoint.path} (${error.runtimeType}).',
      );
      throw const AdminAuthException(
        'Tidak dapat menjangkau server. Periksa koneksi dan konfigurasi CORS.',
      );
    } on TimeoutException {
      throw const AdminAuthException(
        'Server terlalu lama merespons. Coba lagi.',
      );
    } finally {
      if (client == null) requestClient.close();
    }
  }

  static Map<String, dynamic> _map(Object? value) {
    if (value is String) {
      try {
        final decoded = jsonDecode(value);
        return decoded is Map<String, dynamic> ? decoded : const {};
      } on FormatException {
        return const {};
      }
    }
    return value is Map<String, dynamic> ? value : const {};
  }
}

void _adminDebug(String message) {
  assert(() {
    developer.log(message, name: 'banjir_sumbar.admin_auth');
    return true;
  }());
}
