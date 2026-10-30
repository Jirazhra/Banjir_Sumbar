import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/donation_campaign.dart';
import 'report_api_client.dart' show reportsApiBaseUrl;
import 'report_photo_picker.dart';

class DonationApiException implements Exception {
  const DonationApiException(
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

class DonationCampaignDetail {
  const DonationCampaignDetail(this.campaign, this.paymentAccount);
  final DonationCampaign campaign;
  final DonationPaymentAccount? paymentAccount;
}

class DonationApiClient {
  DonationApiClient({this.client, String? baseUrl})
    : _baseUrl = baseUrl ?? reportsApiBaseUrl;
  final http.Client? client;
  final String _baseUrl;
  Uri _base() {
    final u = Uri.tryParse(_baseUrl);
    if (u == null ||
        !u.isAbsolute ||
        !['http', 'https'].contains(u.scheme) ||
        u.host.isEmpty ||
        u.userInfo.isNotEmpty ||
        (u.path.isNotEmpty && u.path != '/') ||
        u.hasQuery ||
        u.hasFragment) {
      throw const DonationApiException('Alamat API donasi tidak valid.');
    }
    return u;
  }

  Future<List<DonationCampaign>> fetchPublished() async {
    final data = await _get(
      _base().replace(path: '/api/donation-campaigns.php'),
    );
    final rows = data['campaigns'];
    if (data['success'] != true || rows is! List) {
      throw const DonationApiException(
        'Respons daftar kampanye tidak sesuai format.',
      );
    }
    try {
      return rows
          .map((r) => DonationCampaign.fromJson(r, baseUri: _base()))
          .toList();
    } on FormatException {
      throw const DonationApiException(
        'Data kampanye dari server tidak valid.',
      );
    }
  }

  Future<DonationCampaignDetail> fetchDetail(String id) async {
    final u = _base().replace(
      path: '/api/donation-campaigns/detail.php',
      queryParameters: {'id': id},
    );
    final data = await _get(u);
    if (data['success'] != true || data['campaign'] is! Map) {
      throw DonationApiException(
        data['message'] is String
            ? data['message'] as String
            : 'Kampanye tidak ditemukan.',
        statusCode: 404,
      );
    }
    try {
      return DonationCampaignDetail(
        DonationCampaign.fromJson(data['campaign'], baseUri: _base()),
        data['payment_account'] == null
            ? null
            : DonationPaymentAccount.fromJson(data['payment_account']),
      );
    } on FormatException {
      throw const DonationApiException(
        'Detail kampanye dari server tidak valid.',
      );
    }
  }

  Future<String> submit({
    required String campaignId,
    required int amountRupiah,
    required String donorName,
    required String donorContact,
    required bool anonymous,
    required ReportPhotoSelection proof,
  }) async {
    final endpoint = _base().replace(path: '/api/donation-confirmations.php');
    final c = client ?? http.Client();
    try {
      final req = http.MultipartRequest('POST', endpoint)
        ..headers['Accept'] = 'application/json'
        ..fields['campaign_id'] = campaignId
        ..fields['amount_rupiah'] = amountRupiah.toString()
        ..fields['donor_name'] = donorName
        ..fields['donor_contact'] = donorContact
        ..fields['is_anonymous'] = anonymous ? '1' : '0'
        ..files.add(
          http.MultipartFile.fromBytes(
            'proof',
            proof.bytes,
            filename: proof.name,
          ),
        );
      final streamed = await c.send(req).timeout(const Duration(seconds: 30));
      final res = await http.Response.fromStream(streamed)
          .timeout(const Duration(seconds: 30));
      final data = _decode(res.body);
      if (res.statusCode < 200 || res.statusCode >= 300) {
        final raw = data['errors'];
        final fieldErrors = <String, String>{};
        if (raw is Map) {
          for (final e in raw.entries) {
            if (e.key is String && e.value is String) {
              fieldErrors[e.key as String] = e.value as String;
            }
          }
        }
        throw DonationApiException(
          data['message'] is String
              ? data['message'] as String
              : 'Konfirmasi donasi gagal.',
          statusCode: res.statusCode,
          fieldErrors: fieldErrors,
        );
      }
      final item = data['donation'];
      if (data['success'] != true ||
          item is! Map ||
          item['id'] is! String ||
          item['status'] != 'pending') {
        throw const DonationApiException(
          'Respons konfirmasi donasi tidak valid.',
        );
      }
      return item['id'] as String;
    } on http.ClientException {
      throw const DonationApiException(
        'Tidak dapat terhubung ke server donasi.',
      );
    } on TimeoutException {
      throw const DonationApiException('Server terlalu lama merespons.');
    } finally {
      if (client == null) c.close();
    }
  }

  Future<Map<String, dynamic>> _get(Uri u) async {
    final c = client ?? http.Client();
    try {
      final r = await c
          .get(u, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 25));
      final d = _decode(r.body);
      if (r.statusCode != 200) {
        throw DonationApiException(
          d['message'] is String
              ? d['message'] as String
              : 'Donasi gagal dimuat.',
          statusCode: r.statusCode,
        );
      }
      return d;
    } on http.ClientException {
      throw const DonationApiException(
        'Tidak dapat terhubung ke server donasi.',
      );
    } on TimeoutException {
      throw const DonationApiException('Server donasi terlalu lama merespons.');
    } finally {
      if (client == null) c.close();
    }
  }

  Map<String, dynamic> _decode(String body) {
    try {
      final v = jsonDecode(body);
      if (v is Map<String, dynamic>) return v;
    } on FormatException {
      // Non-JSON bodies use the same generic response error as non-object JSON.
    }
    throw const DonationApiException('Respons server donasi tidak valid.');
  }
}
