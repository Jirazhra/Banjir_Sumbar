import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/services/ai_river_watch_api_client.dart';

void main() {
  group('AiRiverWatchApiClient', () {
    final payload = {
      'success': true,
      'prototype_only': true,
      'device_id': 'prototype-01',
      'latest': {
        'id': 174,
        'device_id': 'prototype-01',
        'height_cm': 6.5,
        'diagnostic_score': 9.51,
        'measured_at_utc': '2026-11-23T08:05:43Z',
        'received_at_utc': '2026-11-23T08:05:43Z',
        'source_mode': 'camera_clear_v2',
        'is_prototype': true,
      },
      'fresh': true,
      'age_seconds': 2,
      'readings': [
        {
          'id': 174,
          'device_id': 'prototype-01',
          'height_cm': 6.5,
          'diagnostic_score': 9.51,
          'measured_at_utc': '2026-11-23T08:05:43Z',
          'received_at_utc': '2026-11-23T08:05:43Z',
          'source_mode': 'camera_clear_v2',
          'is_prototype': true,
        },
      ],
    };

    test('berhasil mengambil dan membaca snapshot API', () async {
      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/ai-river-watch.php');
        expect(request.url.queryParameters['device_id'], 'prototype-01');
        expect(request.url.queryParameters['limit'], '5');

        return http.Response(
          jsonEncode(payload),
          200,
          headers: {'content-type': 'application/json'},
        );
      });

      final api = AiRiverWatchApiClient(
        client: client,
        baseUrl: 'http://127.0.0.1:8001',
      );

      final result = await api.fetchSnapshot(limit: 5);

      expect(result.latest, isNotNull);
      expect(result.latest!.heightCm, 6.5);
      expect(result.latest!.deviceId, 'prototype-01');
      expect(result.latest!.sourceMode, 'camera_clear_v2');
      expect(result.readings.length, 1);
      expect(result.fresh, true);
      expect(result.ageSeconds, 2);
    });

    test('berhasil menangani snapshot tanpa pembacaan', () async {
      final emptyPayload = {
        'success': true,
        'latest': null,
        'fresh': false,
        'age_seconds': null,
        'readings': [],
      };

      final client = MockClient((request) async {
        return http.Response(jsonEncode(emptyPayload), 200);
      });

      final api = AiRiverWatchApiClient(
        client: client,
        baseUrl: 'http://127.0.0.1:8001',
      );

      final result = await api.fetchSnapshot();

      expect(result.latest, isNull);
      expect(result.readings, isEmpty);
      expect(result.fresh, false);
      expect(result.ageSeconds, isNull);
    });

    test('menangani respons backend yang gagal', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'Backend belum siap.',
          }),
          500,
        );
      });

      final api = AiRiverWatchApiClient(
        client: client,
        baseUrl: 'http://127.0.0.1:8001',
      );

      await expectLater(
        api.fetchSnapshot(),
        throwsA(
          isA<AiRiverWatchApiException>().having(
            (error) => error.message,
            'message',
            'Backend belum siap.',
          ),
        ),
      );
    });

    test('menangani respons JSON yang tidak valid', () async {
      final client = MockClient((request) async {
        return http.Response('{json tidak valid', 200);
      });

      final api = AiRiverWatchApiClient(
        client: client,
        baseUrl: 'http://127.0.0.1:8001',
      );

      await expectLater(
        api.fetchSnapshot(),
        throwsA(
          isA<AiRiverWatchApiException>().having(
            (error) => error.message,
            'message',
            'Format data backend tidak valid.',
          ),
        ),
      );
    });

    test('menolak alamat backend yang tidak valid', () async {
      final api = AiRiverWatchApiClient(
        client: MockClient((request) async {
          return http.Response('{}', 200);
        }),
        baseUrl: 'alamat-backend-tidak-valid',
      );

      await expectLater(
        api.fetchSnapshot(),
        throwsA(
          isA<AiRiverWatchApiException>().having(
            (error) => error.message,
            'message',
            contains('Alamat backend tidak valid'),
          ),
        ),
      );
    });
  });
}
