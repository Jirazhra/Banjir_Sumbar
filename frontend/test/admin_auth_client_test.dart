import 'dart:convert';
import 'dart:typed_data';

import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:banjir_sumbar/models/flood_report.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('memuat dokumen Volunteer dengan Bearer pada API port 8001', () async {
    final token = List.filled(64, 'f').join();
    final fixtures = <String, ({String mime, List<int> bytes})>{
      'vdoc-aaaaaaaaaaaaaaaaaaaaaaaa': (
        mime: 'application/pdf',
        bytes: [...'%PDF-1.4\n%%EOF\n'.codeUnits],
      ),
      'vdoc-bbbbbbbbbbbbbbbbbbbbbbbb': (
        mime: 'image/png',
        bytes: Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10]),
      ),
    };
    final mock = MockClient((request) async {
      if (request.url.path.endsWith('/login.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'access_token': token,
            'admin': {
              'id': 11,
              'email': 'admin@example.test',
              'display_name': 'Admin Uji',
            },
          }),
          200,
        );
      }
      expect(request.url.origin, 'http://127.0.0.1:8001');
      expect(request.url.path, '/api/admin/volunteer-documents.php');
      expect(request.method, 'GET');
      expect(request.headers['authorization'], 'Bearer $token');
      expect(request.headers['accept'], 'application/pdf, image/jpeg, image/png');
      final fixture = fixtures[request.url.queryParameters['id']]!;
      return http.Response.bytes(
        fixture.bytes,
        200,
        headers: {'content-type': fixture.mime},
      );
    });
    addTearDown(mock.close);
    final client = AdminAuthClient(client: mock);
    await client.login(email: 'admin@example.test', password: 'test-only');

    for (final entry in fixtures.entries) {
      final result = await client.fetchVolunteerDocument(entry.key);
      expect(result.mimeType, entry.value.mime);
      expect(result.bytes, orderedEquals(entry.value.bytes));
    }
  });

  test('membedakan kegagalan sesi, izin, dokumen, dan server', () async {
    final token = List.filled(64, 'a').join();
    for (final (status, message) in <(int, String)>[
      (401, 'Sesi admin berakhir'),
      (403, 'tidak memiliki kewenangan'),
      (404, 'Dokumen tidak ditemukan'),
      (500, 'Server gagal membaca'),
    ]) {
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/login.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'access_token': token,
              'admin': {
                'id': 12,
                'email': 'admin@example.test',
                'display_name': 'Admin Uji',
              },
            }),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer $token');
        return http.Response(
          jsonEncode({'success': false, 'message': 'DATA UJI'}),
          status,
        );
      });
      addTearDown(mock.close);
      final client = AdminAuthClient(client: mock);
      await client.login(email: 'admin@example.test', password: 'test-only');
      await expectLater(
        client.fetchVolunteerDocument('vdoc-aaaaaaaaaaaaaaaaaaaaaaaa'),
        throwsA(
          isA<AdminAuthException>()
              .having((error) => error.statusCode, 'HTTP status', status)
              .having((error) => error.message, 'clear reason', contains(message)),
        ),
      );
      if (status == 401) expect(client.hasToken, isFalse);
    }
  });

  test('login verifies bearer session and logout clears local token', () async {
    final token = List.filled(64, 'a').join();
    var calls = 0;
    final mock = MockClient((request) async {
      calls++;
      if (request.url.path.endsWith('/login.php')) {
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['email'], 'admin@example.com');
        expect(body['password'], 'private-test-password');
        return http.Response(
          jsonEncode({
            'success': true,
            'token_type': 'Bearer',
            'access_token': token,
            'expires_at': '2026-10-26T14:00:00Z',
            'admin': {
              'id': 7,
              'email': 'admin@example.com',
              'display_name': 'Admin Uji',
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer $token');
      if (request.url.path.endsWith('/me.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'admin': {
              'id': 7,
              'email': 'admin@example.com',
              'display_name': 'Admin Uji',
            },
          }),
          200,
        );
      }
      expect(request.url.path.endsWith('/logout.php'), isTrue);
      return http.Response(jsonEncode({'success': true}), 200);
    });
    addTearDown(mock.close);

    final auth = AdminAuthClient(client: mock);
    final profile = await auth.login(
      email: ' admin@example.com ',
      password: 'private-test-password',
    );
    expect(profile.displayName, 'Admin Uji');
    expect(auth.hasToken, isTrue);
    expect((await auth.currentAdmin()).id, 7);
    await auth.logout();
    expect(auth.hasToken, isFalse);
    await expectLater(auth.currentAdmin(), throwsA(isA<AdminAuthException>()));
    expect(calls, 3);
  });

  test('returns generic server validation message for failed login', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Email atau password admin tidak benar.',
        }),
        401,
      ),
    );
    addTearDown(mock.close);
    final auth = AdminAuthClient(client: mock);
    await expectLater(
      auth.login(email: 'admin@example.com', password: 'incorrect'),
      throwsA(
        isA<AdminAuthException>().having(
          (error) => error.statusCode,
          'statusCode',
          401,
        ),
      ),
    );
    expect(auth.hasToken, isFalse);
  });

  test(
    'uses bearer authentication for manual alert list, create, and update',
    () async {
      final token = List.filled(64, 'd').join();
      final id = 'alert-aaaaaaaaaaaaaaaaaaaaaaaa';
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/login.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'access_token': token,
              'admin': {
                'id': 8,
                'email': 'admin@example.com',
                'display_name': 'Admin Uji',
              },
            }),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer $token');
        if (request.url.path.endsWith('/alerts.php') &&
            request.method == 'POST') {
          final payload = jsonDecode(request.body) as Map<String, dynamic>;
          expect(payload['status'], 'draft');
          expect(payload['is_active'], isTrue);
          return http.Response(
            jsonEncode({
              'success': true,
              'alert': {'id': id},
            }),
            201,
          );
        }
        if (request.url.path.endsWith('/alerts.php')) {
          expect(request.method, 'GET');
          return http.Response(
            jsonEncode({
              'success': true,
              'alerts': [
                {
                  'id': id,
                  'title': 'DATA UJI peringatan',
                  'message': 'DATA UJI isi',
                  'region_name': null,
                  'station_id': null,
                  'station_name': null,
                  'station_area': null,
                  'source_name': 'DATA UJI sumber',
                  'status': 'draft',
                  'is_active': true,
                  'published_at': null,
                  'updated_at': '2026-10-28T10:00:00+07:00',
                },
              ],
            }),
            200,
          );
        }
        expect(request.url.path, '/api/admin/alerts/update.php');
        expect(request.method, 'POST');
        final payload = jsonDecode(request.body) as Map<String, dynamic>;
        expect(payload['id'], id);
        expect(payload['is_active'], isFalse);
        return http.Response(
          jsonEncode({
            'success': true,
            'alert': {'id': id, 'status': 'draft', 'is_active': false},
          }),
          200,
        );
      });
      addTearDown(mock.close);
      final client = AdminAuthClient(client: mock);
      await client.login(
        email: 'admin@example.com',
        password: 'test-only-password',
      );
      expect(
        await client.createAlert({
          'title': 'DATA UJI peringatan',
          'message': 'DATA UJI isi',
          'region_name': null,
          'station_id': null,
          'source_name': 'DATA UJI sumber',
          'status': 'draft',
          'is_active': true,
        }),
        id,
      );
      expect((await client.fetchAdminAlerts()).single.id, id);
      await client.updateAlert({
        'id': id,
        'title': 'DATA UJI peringatan',
        'message': 'DATA UJI isi',
        'region_name': null,
        'station_id': null,
        'source_name': 'DATA UJI sumber',
        'status': 'draft',
        'is_active': false,
      });
    },
  );

  test(
    'loads protected admin reports and posts status with bearer token',
    () async {
      final token = List.filled(64, 'b').join();
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/login.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'access_token': token,
              'admin': {
                'id': 1,
                'email': 'admin@example.com',
                'display_name': 'Admin',
              },
            }),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer $token');
        if (request.url.path.endsWith('/reports.php')) {
          expect(request.method, 'GET');
          return http.Response(
            jsonEncode({
              'success': true,
              'reports': [
                {
                  'id': 'report-1',
                  'location': 'Kota Padang',
                  'description': 'Genangan pada jalan utama.',
                  'occurred_at': '2026-10-26T09:00:00+07:00',
                  'flood_depth_cm': 12.5,
                  'status': 'menunggu',
                  'reported_at': '2026-10-26T10:00:00+07:00',
                  'photo_url': '/api/report-photo.php?id=report-1',
                },
              ],
            }),
            200,
          );
        }
        expect(request.url.path, '/api/admin/reports/status.php');
        expect(request.method, 'POST');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['report_id'], 'report-1');
        expect(body['status'], 'ditolak');
        expect(body['rejection_reason'], 'Lokasi tidak dapat diverifikasi.');
        return http.Response(
          jsonEncode({
            'success': true,
            'report': {'id': 'report-1', 'status': 'ditolak'},
          }),
          200,
        );
      });
      addTearDown(mock.close);
      final client = AdminAuthClient(client: mock);
      await client.login(email: 'admin@example.com', password: 'password-test');
      final reports = await client.fetchReports();
      expect(reports.single.status, FloodReportStatus.pending);
      await client.updateReportStatus(
        reportId: reports.single.id,
        status: 'ditolak',
        rejectionReason: 'Lokasi tidak dapat diverifikasi.',
      );
    },
  );

  test(
    'loads station data and uses authenticated admin station endpoints',
    () async {
      final token = List.filled(64, 'c').join();
      final admin = {
        'success': true,
        'admin': {
          'id': 3,
          'email': 'admin@example.com',
          'display_name': 'Admin',
        },
      };
      final station = {
        'id': 'station-test',
        'name': 'Pos Uji',
        'area': 'Wilayah Uji',
        'street_name': null,
        'station_type': 'awlr_arr',
        'latitude': -0.9,
        'longitude': 100.4,
        'source_name': null,
        'thresholds_cm': null,
        'status': null,
        'latest_water_level': {
          'value_cm': 12.5,
          'measured_at': '2026-10-26T10:00:00+07:00',
        },
        'latest_rainfall': {
          'value_mm': 2,
          'measured_at': '2026-10-26T10:00:00+07:00',
        },
        'water_level_history_24h': [
          {'value_cm': 12.5, 'measured_at': '2026-10-26T10:00:00+07:00'},
        ],
        'rainfall_history_24h': [
          {'value_mm': 2, 'measured_at': '2026-10-26T10:00:00+07:00'},
        ],
      };
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/login.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'access_token': token,
              'admin': admin['admin'],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/me.php')) {
          expect(request.headers['authorization'], 'Bearer $token');
          return http.Response(jsonEncode(admin), 200);
        }
        if (request.url.path == '/api/stations.php') {
          expect(request.method, 'GET');
          expect(request.headers.containsKey('authorization'), isFalse);
          return http.Response(
            jsonEncode({
              'success': true,
              'stations': [station],
            }),
            200,
          );
        }
        if (request.url.path == '/api/stations/detail.php') {
          expect(request.url.queryParameters['id'], 'station-test');
          return http.Response(
            jsonEncode({'success': true, 'station': station}),
            200,
          );
        }
        expect(request.headers['authorization'], 'Bearer $token');
        expect(request.headers['content-type'], startsWith('application/json'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        if (request.url.path == '/api/admin/stations.php') {
          expect(request.method, 'POST');
          expect(body['station_type'], 'awlr_arr');
          return http.Response(
            jsonEncode({
              'success': true,
              'station': {'id': 'station-created'},
            }),
            201,
          );
        }
        if (request.url.path == '/api/admin/stations/update.php') {
          expect(body['id'], 'station-test');
          return http.Response(
            jsonEncode({
              'success': true,
              'station': {'id': 'station-test'},
            }),
            200,
          );
        }
        if (request.url.path == '/api/admin/water-level-measurements.php') {
          expect(body['value_cm'], 12.5);
          expect(body['source_name'], 'DATA UJI petugas');
          expect(body['is_training'], isFalse);
          return http.Response(
            jsonEncode({'success': true, 'measurement': body}),
            201,
          );
        }
        expect(request.url.path, '/api/admin/rainfall-measurements.php');
        expect(body['value_mm'], 2);
        expect(body['period_start'], '2026-10-26T09:00:00+07:00');
        expect(body['period_end'], '2026-10-26T10:00:00+07:00');
        expect(body['source_name'], 'DATA UJI pencatat');
        expect(body['is_training'], isTrue);
        return http.Response(
          jsonEncode({'success': true, 'measurement': body}),
          201,
        );
      });
      addTearDown(mock.close);

      final client = AdminAuthClient(client: mock);
      await client.login(
        email: 'admin@example.com',
        password: 'test-password-only',
      );
      final stations = await client.fetchStations();
      expect(stations.single.supportsWaterLevel, isTrue);
      expect(stations.single.supportsRainfall, isTrue);
      expect(stations.single.status, isNull);
      final detail = await client.fetchStationDetail('station-test');
      expect(detail.waterLevelHistory.single.value, 12.5);
      expect(detail.rainfallHistory.single.value, 2);
      expect(
        await client.createStation({
          'name': 'Pos Uji',
          'station_type': 'awlr_arr',
        }),
        'station-created',
      );
      await client.updateStation({'id': 'station-test'});
      await client.recordWaterLevel(
        stationId: 'station-test',
        valueCm: 12.5,
        measuredAt: '2026-10-26T10:00:00+07:00',
        sourceName: 'DATA UJI petugas',
        isTraining: false,
      );
      await client.recordRainfall(
        stationId: 'station-test',
        valueMm: 2,
        measuredAt: '2026-10-26T10:00:00+07:00',
        periodStart: '2026-10-26T09:00:00+07:00',
        periodEnd: '2026-10-26T10:00:00+07:00',
        sourceName: 'DATA UJI pencatat',
        isTraining: true,
      );
    },
  );

  test(
    'sends evacuation payload contract and preserves HTTP 422 field errors',
    () async {
      final token = List.filled(64, 'd').join();
      final mock = MockClient((request) async {
        if (request.url.path.endsWith('/login.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'access_token': token,
              'admin': {
                'id': 9,
                'email': 'admin@example.com',
                'display_name': 'Admin',
              },
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/me.php')) {
          return http.Response(
            jsonEncode({
              'success': true,
              'admin': {
                'id': 9,
                'email': 'admin@example.com',
                'display_name': 'Admin',
              },
            }),
            200,
          );
        }
        expect(request.method, 'POST');
        expect(request.url.path, '/api/admin/evacuation-locations.php');
        expect(request.headers['authorization'], 'Bearer $token');
        expect(request.headers['content-type'], startsWith('application/json'));
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['location_type'], 'evacuation_point');
        expect(body['latitude'], -0.95);
        expect(body['longitude'], 100.36);
        expect(body['facilities'], isNull);
        expect(body['operational_status'], isNull);
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Validasi lokasi evakuasi gagal.',
            'errors': {'latitude': 'Lintang harus antara -90 dan 90.'},
          }),
          422,
        );
      });
      addTearDown(mock.close);
      final client = AdminAuthClient(client: mock);
      await client.login(
        email: 'admin@example.com',
        password: 'DATA-UJI-only-password',
      );
      await expectLater(
        client.createEvacuationLocation({
          'name': 'DATA UJI lokasi',
          'location_type': 'evacuation_point',
          'area': 'Kota Padang',
          'latitude': -0.95,
          'longitude': 100.36,
          'facilities': null,
          'operational_status': null,
        }),
        throwsA(
          isA<AdminAuthException>()
              .having((error) => error.statusCode, 'statusCode', 422)
              .having(
                (error) => error.fieldErrors['latitude'],
                'latitude error',
                'Lintang harus antara -90 dan 90.',
              ),
        ),
      );
      expect(client.hasToken, isTrue);
    },
  );

  test('manages news through the authenticated admin API', () async {
    final token = List.filled(64, 'e').join();
    final calls = <String>[];
    final mock = MockClient((request) async {
      calls.add('${request.method} ${request.url.path}');
      if (request.url.path.endsWith('/login.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'access_token': token,
            'admin': {
              'id': 10,
              'email': 'admin@example.com',
              'display_name': 'Admin',
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer $token');
      if (request.url.path.endsWith('/me.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'admin': {
              'id': 10,
              'email': 'admin@example.com',
              'display_name': 'Admin',
            },
          }),
          200,
        );
      }
      if (request.url.path == '/api/admin/news.php' &&
          request.method == 'GET') {
        return http.Response(jsonEncode({'success': true, 'news': []}), 200);
      }
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['title'], 'DATA UJI berita');
      expect(payload['source_name'], 'DATA UJI sumber');
      expect(payload['article_url'], 'https://source.example.test/article');
      if (request.url.path == '/api/admin/news.php') {
        expect(payload['status'], 'draft');
        return http.Response(
          jsonEncode({
            'success': true,
            'news': {'id': 'news-aaaaaaaaaaaaaaaaaaaaaaaa'},
          }),
          201,
        );
      }
      expect(request.url.path, '/api/admin/news/update.php');
      expect(payload['id'], 'news-aaaaaaaaaaaaaaaaaaaaaaaa');
      expect(payload['status'], 'published');
      return http.Response(
        jsonEncode({
          'success': true,
          'news': {'id': payload['id'], 'status': 'published'},
        }),
        200,
      );
    });
    addTearDown(mock.close);
    final client = AdminAuthClient(client: mock);
    await client.login(
      email: 'admin@example.com',
      password: 'DATA-UJI-only-password',
    );
    expect(await client.fetchAdminNews(), isEmpty);
    const draft = {
      'title': 'DATA UJI berita',
      'summary': 'Ringkasan DATA UJI',
      'image_url': 'https://source.example.test/manual-image.png',
      'source_name': 'DATA UJI sumber',
      'article_url': 'https://source.example.test/article',
      'status': 'draft',
    };
    expect(await client.createNews(draft), 'news-aaaaaaaaaaaaaaaaaaaaaaaa');
    await client.updateNews({
      ...draft,
      'id': 'news-aaaaaaaaaaaaaaaaaaaaaaaa',
      'status': 'published',
    });
    expect(
      calls.where((call) => call == 'POST /api/admin/news.php'),
      hasLength(1),
    );
    expect(
      calls.where((call) => call == 'POST /api/admin/news/update.php'),
      hasLength(1),
    );
  });
}
