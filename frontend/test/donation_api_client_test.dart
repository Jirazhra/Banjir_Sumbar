import 'dart:convert';
import 'dart:typed_data';

import 'package:banjir_sumbar/services/donation_api_client.dart';
import 'package:banjir_sumbar/services/report_photo_picker.dart';
import 'package:banjir_sumbar/utils/currency_format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _campaign({int total = 0}) => {
  'id': 'campaign-aaaaaaaaaaaaaaaaaaaaaaaa',
  'title': 'DATA UJI Kampanye',
  'description': 'Kampanye untuk tes API Donasi.',
  'location': 'DATA UJI',
  'organizer': 'DATA UJI',
  'target_rupiah': 10000000,
  'total_verified_rupiah': total,
  'starts_at': null,
  'ends_at': null,
  'image_url': null,
  'status': 'published',
};

void main() {
  test('formatter rupiah hanya mengubah tampilan', () {
    expect(formatRupiah(9876543210), 'Rp 9.876.543.210');
    expect(9876543210, 9876543210);
  });

  test('membaca nominal total terverifikasi sebagai integer rupiah', () async {
    final api = DonationApiClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'campaigns': [_campaign(total: 12345678)],
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    final campaigns = await api.fetchPublished();

    expect(campaigns.single.totalCollectedRupiah, 12345678);
    expect(campaigns.single.targetRupiah, 10000000);
  });

  test('mengirim nominal tepat dan menerima konfirmasi pending', () async {
    const amount = 9876543210;
    var requestWasValid = false;
    final api = DonationApiClient(
      client: MockClient((request) async {
        requestWasValid =
            request.url.path == '/api/donation-confirmations.php' &&
            request.body.contains('amount_rupiah') &&
            request.body.contains('$amount') &&
            request.body.contains('campaign-aaaaaaaaaaaaaaaaaaaaaaaa') &&
            request.body.contains('is_anonymous') &&
            request.body.contains('proof') &&
            !request.body.contains('name="status"');
        return http.Response(
          jsonEncode({
            'success': true,
            'donation': {
              'id': 'donation-bbbbbbbbbbbbbbbbbbbbbbbb',
              'status': 'pending',
            },
          }),
          201,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final id = await api.submit(
      campaignId: 'campaign-aaaaaaaaaaaaaaaaaaaaaaaa',
      amountRupiah: amount,
      donorName: '',
      donorContact: '',
      anonymous: true,
      proof: ReportPhotoSelection(
        bytes: Uint8List.fromList([1, 2, 3]),
        name: 'DATA-UJI.png',
      ),
    );

    expect(requestWasValid, isTrue);
    expect(id, 'donation-bbbbbbbbbbbbbbbbbbbbbbbb');
  });

  test('menolak respons sukses yang bukan berstatus pending', () async {
    final api = DonationApiClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'donation': {
              'id': 'donation-bbbbbbbbbbbbbbbbbbbbbbbb',
              'status': 'verified',
            },
          }),
          201,
          headers: {'content-type': 'application/json'},
        ),
      ),
    );

    await expectLater(
      api.submit(
        campaignId: 'campaign-aaaaaaaaaaaaaaaaaaaaaaaa',
        amountRupiah: 50000,
        donorName: 'DATA UJI',
        donorContact: '',
        anonymous: false,
        proof: ReportPhotoSelection(
          bytes: Uint8List.fromList([1]),
          name: 'DATA-UJI.png',
        ),
      ),
      throwsA(isA<DonationApiException>()),
    );
  });
}
