import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:banjir_sumbar/services/report_api_client.dart';

void main() {
  test(
    'loads public report fields from GET endpoint and resolves photo URL',
    () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.toString(), 'http://127.0.0.1:8001/api/reports.php');
        return http.Response(
          jsonEncode({
            'success': true,
            'reports': [
              {
                'id': 'report-test-1',
                'location': 'Kota Padang',
                'description': 'Genangan di jalan utama.',
                'occurred_at': '2026-10-26T09:00:00+07:00',
                'flood_depth_cm': 12.5,
                'status': 'menunggu',
                'reported_at': '2026-10-26T10:00:00+07:00',
                'photo_url': '/api/report-photo.php?id=report-test-1',
              },
            ],
          }),
          200,
        );
      });
      addTearDown(mockClient.close);
      final reports = await ReportApiClient(client: mockClient).fetchReports();
      expect(reports, hasLength(1));
      expect(reports.single.status.name, 'pending');
      expect(
        reports.single.photoUrl,
        'http://127.0.0.1:8001/api/report-photo.php?id=report-test-1',
      );
      expect(reports.single.isSimulation, isFalse);
      expect(reports.single.floodDepthCm, 12.5);
    },
  );

  test(
    'keeps legacy reports without coordinates and parses optional coordinates',
    () {
      final endpoint = Uri.parse('http://127.0.0.1:8001/api/reports.php');
      final base = {
        'id': 'report-legacy',
        'location': 'Kabupaten Padang Pariaman',
        'description': 'Laporan lama tanpa koordinat.',
        'occurred_at': '2026-10-26T09:00:00+07:00',
        'flood_depth_cm': null,
        'status': 'terverifikasi',
        'reported_at': '2026-10-26T10:00:00+07:00',
        'photo_url': '/api/report-photo.php?id=report-legacy',
      };
      final legacy = ReportApiClient.parseReportApiRecord(base, endpoint);
      expect(legacy.latitude, isNull);
      expect(legacy.longitude, isNull);
      final located = ReportApiClient.parseReportApiRecord({
        ...base,
        'latitude': -0.9471,
        'longitude': 100.3543,
      }, endpoint);
      expect(located.latitude, -0.9471);
      expect(located.longitude, 100.3543);
    },
  );

  test('formats picked event time as the API ISO 8601 WIB offset', () {
    expect(
      formatReportTimeForApi(DateTime(2026, 10, 26, 10, 30, 5)),
      '2026-10-26T10:30:05+07:00',
    );
  });

  test('sends contract fields and photo bytes as multipart and reads server receipt', () async {
    final mockClient = MockClient((request) async {
      final requestCopy = request;
      expect(requestCopy.method, 'POST');
      expect(
        requestCopy.url.toString(),
        'http://127.0.0.1:8001/api/reports.php',
      );
      expect(
        requestCopy.headers['content-type'],
        startsWith('multipart/form-data; boundary='),
      );
      final body = latin1.decode(requestCopy.bodyBytes);
      expect(body, contains('name="location"\r\n\r\nJalan Uji, Kota Padang'));
      expect(
        body,
        contains('name="description"\r\n\r\nKondisi genangan untuk uji API.'),
      );
      expect(
        body,
        contains('name="occurred_at"\r\n\r\n2026-10-26T10:30:05+07:00'),
      );
      expect(body, contains('name="flood_depth_cm"\r\n\r\n12.5'));
      expect(body, contains('name="photo"; filename="uji.png"'));
      expect(body, contains('\u0001\u0002\u0003\u0004'));
      return http.Response(
        jsonEncode({
          'success': true,
          'report': {
            'id': 'report-${List.filled(32, '1').join()}',
            'status': 'menunggu',
          },
        }),
        201,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(mockClient.close);

    final receipt = await ReportApiClient(client: mockClient).sendReport(
      location: ' Jalan Uji, Kota Padang ',
      description: ' Kondisi genangan untuk uji API. ',
      photoBytes: Uint8List.fromList([1, 2, 3, 4]),
      photoName: 'C:\\tmp\\uji.png',
      occurredAt: DateTime(2026, 10, 26, 10, 30, 5),
      floodDepthCm: 12.5,
    );

    expect(receipt.id, 'report-${List.filled(32, '1').join()}');
    expect(receipt.status, 'menunggu');
  });

  test(
    'sends optional coordinates together with the existing photo upload',
    () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        final body = latin1.decode(request.bodyBytes);
        expect(body, contains('name="latitude"\r\n\r\n-0.9471'));
        expect(body, contains('name="longitude"\r\n\r\n100.3543'));
        expect(body, contains('name="photo"; filename="uji.png"'));
        return http.Response(
          jsonEncode({
            'success': true,
            'report': {
              'id': 'report-${List.filled(32, '2').join()}',
              'status': 'menunggu',
            },
          }),
          201,
        );
      });
      addTearDown(mockClient.close);
      final receipt = await ReportApiClient(client: mockClient).sendReport(
        location: 'Alamat manual laporan',
        description: 'Kondisi genangan untuk uji koordinat.',
        photoBytes: Uint8List.fromList([1, 2, 3]),
        photoName: 'uji.png',
        occurredAt: DateTime(2026, 10, 26, 10),
        latitude: -0.9471,
        longitude: 100.3543,
      );
      expect(receipt.id, 'report-${List.filled(32, '2').join()}');
    },
  );

  test('accepts HTTP 200 only with a valid server-created receipt', () async {
    final validId = 'report-${List.filled(32, 'a').join()}';
    final mockClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'report': {'id': validId, 'status': 'menunggu'},
        }),
        200,
      ),
    );
    addTearDown(mockClient.close);
    final receipt = await ReportApiClient(client: mockClient).sendReport(
      location: 'Alamat manual laporan',
      description: 'Laporan uji respons dengan tanda terima.',
      photoBytes: Uint8List.fromList([1, 2, 3]),
      photoName: 'uji.png',
      occurredAt: DateTime(2026, 10, 26, 10),
    );
    expect(receipt.id, validId);
    expect(receipt.status, 'menunggu');
  });

  test(
    'rejects HTTP 200 pages and receipts with an invalid ID or status',
    () async {
      final responses = [
        http.Response('<html>web page</html>', 200),
        http.Response(
          jsonEncode({
            'success': true,
            'report': {'id': 'not-a-report-id', 'status': 'menunggu'},
          }),
          200,
        ),
        http.Response(
          jsonEncode({
            'success': true,
            'report': {
              'id': 'report-${List.filled(32, 'b').join()}',
              'status': 'terverifikasi',
            },
          }),
          201,
        ),
      ];
      for (final response in responses) {
        final mockClient = MockClient((_) async => response);
        await expectLater(
          ReportApiClient(client: mockClient).sendReport(
            location: 'Alamat manual laporan',
            description: 'Laporan uji respons tanpa tanda terima.',
            photoBytes: Uint8List.fromList([1, 2, 3]),
            photoName: 'uji.png',
            occurredAt: DateTime(2026, 10, 26, 10),
          ),
          throwsA(isA<ReportApiException>()),
        );
        mockClient.close();
      }
    },
  );

  test('manual address and photo request omits absent coordinates', () async {
    final mockClient = MockClient((request) async {
      final body = latin1.decode(request.bodyBytes);
      expect(body, isNot(contains('name="latitude"')));
      expect(body, isNot(contains('name="longitude"')));
      expect(body, contains('name="photo"; filename="legacy.png"'));
      return http.Response(
        jsonEncode({
          'success': true,
          'report': {
            'id': 'report-${List.filled(32, '3').join()}',
            'status': 'menunggu',
          },
        }),
        201,
      );
    });
    addTearDown(mockClient.close);
    await ReportApiClient(client: mockClient).sendReport(
      location: 'Alamat manual laporan',
      description: 'Kondisi genangan untuk uji alamat.',
      photoBytes: Uint8List.fromList([1, 2, 3]),
      photoName: 'legacy.png',
      occurredAt: DateTime(2026, 10, 26, 10),
    );
  });

  test('maps HTTP 422 field errors from server', () async {
    final mockClient = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Validasi laporan gagal.',
          'errors': {'photo': 'Foto kondisi genangan wajib dilampirkan.'},
        }),
        422,
        headers: {'content-type': 'application/json'},
      ),
    );
    addTearDown(mockClient.close);

    await expectLater(
      ReportApiClient(client: mockClient).sendReport(
        location: 'Kota Padang',
        description: 'Keterangan uji formulir API.',
        photoBytes: Uint8List.fromList([1]),
        photoName: 'test.png',
        occurredAt: DateTime(2026, 10, 26, 10),
      ),
      throwsA(
        isA<ReportApiException>()
            .having((error) => error.statusCode, 'statusCode', 422)
            .having(
              (error) => error.fieldErrors['photo'],
              'photo error',
              'Foto kondisi genangan wajib dilampirkan.',
            ),
      ),
    );
  });

  test('keeps transport failures distinct from HTTP responses', () async {
    final mockClient = MockClient(
      (_) async => throw http.ClientException('XMLHttpRequest error.'),
    );
    addTearDown(mockClient.close);

    await expectLater(
      ReportApiClient(client: mockClient).sendReport(
        location: 'Kota Padang',
        description: 'Keterangan uji formulir API.',
        photoBytes: Uint8List.fromList([1]),
        photoName: 'test.png',
        occurredAt: DateTime(2026, 10, 26, 10),
      ),
      throwsA(isA<ReportTransportException>()),
    );
  });

  test(
    'reports invalid compile-time API base URL as configuration error',
    () async {
      await expectLater(
        ReportApiClient(baseUrl: 'not a URL').sendReport(
          location: 'Kota Padang',
          description: 'Keterangan uji formulir API.',
          photoBytes: Uint8List.fromList([1]),
          photoName: 'test.png',
          occurredAt: DateTime(2026, 10, 26, 10),
        ),
        throwsA(isA<ReportConfigurationException>()),
      );
    },
  );
}
