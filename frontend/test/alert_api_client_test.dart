import 'dart:convert';

import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _alert({
  String id = 'alert-aaaaaaaaaaaaaaaaaaaaaaaa',
  String status = 'published',
  bool active = true,
}) => {
  'id': id,
  'title': 'DATA UJI peringatan',
  'message': 'DATA UJI pesan admin',
  'region_name': 'DATA UJI wilayah',
  'station_id': 'station-test',
  'station_name': 'DATA UJI pos',
  'station_area': 'DATA UJI kabupaten',
  'source_name': 'DATA UJI sumber yang dicantumkan admin',
  'status': status,
  'is_active': active,
  'published_at': '2026-10-28T09:00:00+07:00',
  'updated_at': '2026-10-28T09:10:00+07:00',
};

void main() {
  test('loads only the public alert collection response', () async {
    final mock = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/alerts.php');
      expect(request.headers.containsKey('authorization'), isFalse);
      return http.Response(
        jsonEncode({
          'success': true,
          'alerts': [_alert()],
        }),
        200,
      );
    });
    addTearDown(mock.close);
    final alerts = await AlertApiClient(client: mock).fetchPublished();
    expect(
      alerts.single.locationLabel,
      'DATA UJI wilayah · DATA UJI pos · DATA UJI kabupaten',
    );
    expect(
      alerts.single.publishedAt,
      DateTime.parse('2026-10-28T09:00:00+07:00'),
    );
  });

  test('accepts an empty publication list', () async {
    final mock = MockClient(
      (_) async =>
          http.Response(jsonEncode({'success': true, 'alerts': []}), 200),
    );
    addTearDown(mock.close);
    expect(await AlertApiClient(client: mock).fetchPublished(), isEmpty);
  });

  test(
    'loads detail by ID and rejects non-public data even on HTTP 200',
    () async {
      final mock = MockClient((request) async {
        expect(request.url.path, '/api/alerts/detail.php');
        expect(
          request.url.queryParameters['id'],
          'alert-aaaaaaaaaaaaaaaaaaaaaaaa',
        );
        return http.Response(
          jsonEncode({'success': true, 'alert': _alert()}),
          200,
        );
      });
      addTearDown(mock.close);
      final detail = await AlertApiClient(client: mock)
          .fetchDetail('alert-aaaaaaaaaaaaaaaaaaaaaaaa');
      expect(detail.id, 'alert-aaaaaaaaaaaaaaaaaaaaaaaa');

      final draftMock = MockClient(
        (_) async => http.Response(
          jsonEncode({'success': true, 'alert': _alert(status: 'draft')}),
          200,
        ),
      );
      addTearDown(draftMock.close);
      await expectLater(
        AlertApiClient(client: draftMock)
            .fetchDetail('alert-aaaaaaaaaaaaaaaaaaaaaaaa'),
        throwsA(isA<AlertApiException>()),
      );
    },
  );

  test('surfaces server errors', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Peringatan sedang tidak tersedia.',
        }),
        503,
      ),
    );
    addTearDown(mock.close);
    await expectLater(
      AlertApiClient(client: mock).fetchPublished(),
      throwsA(
        isA<AlertApiException>().having(
          (error) => error.statusCode,
          'status',
          503,
        ),
      ),
    );
  });
}
