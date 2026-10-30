import 'dart:convert';

import 'package:banjir_sumbar/services/evacuation_location_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _location({
  String id = 'evac-0123456789abcdef01234567',
  String name = 'DATA UJI Lokasi Evakuasi',
  String type = 'evacuation_point',
  Object? facilities,
  Object? capacity,
}) => {
  'id': id,
  'name': name,
  'location_type': type,
  'address': null,
  'area': 'DATA UJI Kota',
  'subdistrict': null,
  'latitude': -0.9,
  'longitude': 100.4,
  'facilities': facilities,
  'capacity': capacity,
  'contact': null,
  'operating_hours': null,
  'operational_status': null,
  'source_name': 'DATA UJI',
  'is_active': true,
  'updated_at': '2026-10-26T10:00:00+07:00',
};

void main() {
  test(
    'loads public locations and uses the same server ID for detail',
    () async {
      final requests = <http.Request>[];
      final mock = MockClient((request) async {
        requests.add(request);
        expect(request.method, 'GET');
        expect(request.headers.containsKey('authorization'), isFalse);
        if (request.url.path == '/api/evacuation-locations.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'locations': [
                _location(),
                _location(
                  id: 'evac-fedcba9876543210fedcba98',
                  name: 'DATA UJI Posko',
                  type: 'post',
                  facilities: ['DATA UJI'],
                  capacity: 40,
                ),
              ],
            }),
            200,
          );
        }
        expect(request.url.path, '/api/evacuation-locations/detail.php');
        expect(
          request.url.queryParameters['id'],
          'evac-0123456789abcdef01234567',
        );
        return http.Response(
          jsonEncode({'success': true, 'location': _location()}),
          200,
        );
      });
      addTearDown(mock.close);
      final client = EvacuationLocationApiClient(client: mock);

      final rows = await client.fetchLocations();
      expect(rows, hasLength(2));
      expect(rows.first.category.name, 'evacuationPoint');
      expect(rows.first.facilities, isNull);
      expect(rows.last.facilities, ['DATA UJI']);
      expect(rows.last.capacity, 40);
      final detail = await client.fetchLocationDetail(rows.first.id);
      expect(detail.id, rows.first.id);
      expect(requests, hasLength(2));
    },
  );

  test('rejects invalid coordinates and mismatched detail IDs', () async {
    final invalid = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'locations': [_location()..['latitude'] = 91],
        }),
        200,
      ),
    );
    addTearDown(invalid.close);
    await expectLater(
      EvacuationLocationApiClient(client: invalid).fetchLocations(),
      throwsA(isA<EvacuationLocationApiException>()),
    );

    final mismatch = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': true,
          'location': _location(id: 'evac-fedcba9876543210fedcba98'),
        }),
        200,
      ),
    );
    addTearDown(mismatch.close);
    await expectLater(
      EvacuationLocationApiClient(client: mismatch)
          .fetchLocationDetail('evac-0123456789abcdef01234567'),
      throwsA(isA<EvacuationLocationApiException>()),
    );
  });

  test('surfaces a public server failure', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Lokasi DATA UJI tidak tersedia.',
        }),
        500,
      ),
    );
    addTearDown(mock.close);
    await expectLater(
      EvacuationLocationApiClient(client: mock).fetchLocations(),
      throwsA(
        isA<EvacuationLocationApiException>()
            .having((error) => error.statusCode, 'statusCode', 500)
            .having(
              (error) => error.message,
              'message',
              'Lokasi DATA UJI tidak tersedia.',
            ),
      ),
    );
  });
}
