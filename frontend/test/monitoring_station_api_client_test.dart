import 'dart:convert';

import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _station({
  String id = 'station-test',
  String name = 'DATA UJI Pos Pesisir',
  String type = 'awlr_arr',
  Object? water = const {
    'value_cm': 125.5,
    'measured_at': '2026-10-26T10:00:00+07:00',
  },
  Object? rainfall = const {
    'value_mm': 4,
    'measured_at': '2026-10-26T10:00:00+07:00',
  },
}) => {
  'id': id,
  'name': name,
  'area': 'DATA UJI Kabupaten',
  'street_name': null,
  'station_type': type,
  'latitude': -1.1,
  'longitude': 100.2,
  'source_name': 'DATA UJI',
  'thresholds_cm': null,
  'status': null,
  'latest_water_level': water,
  'latest_rainfall': rainfall,
  'water_level_history_24h': [
    {'value_cm': 120, 'measured_at': '2026-10-26T09:00:00+07:00'},
    {'value_cm': 125.5, 'measured_at': '2026-10-26T10:00:00+07:00'},
  ],
  'rainfall_history_24h': [
    {'value_mm': 2, 'measured_at': '2026-10-26T09:00:00+07:00'},
    {'value_mm': 4, 'measured_at': '2026-10-26T10:00:00+07:00'},
  ],
};

void main() {
  test('loads public station list and detail by server ID', () async {
    final requests = <http.Request>[];
    final mock = MockClient((request) async {
      requests.add(request);
      expect(request.method, 'GET');
      expect(request.headers.containsKey('authorization'), isFalse);
      if (request.url.path == '/api/stations.php') {
        return http.Response(
          jsonEncode({
            'success': true,
            'stations': [
              _station(),
              _station(
                id: 'station-cctv',
                name: 'CCTV DATA UJI',
                type: 'cctv',
                water: null,
                rainfall: null,
              ),
            ],
          }),
          200,
        );
      }
      expect(request.url.path, '/api/stations/detail.php');
      expect(request.url.queryParameters['id'], 'station-test');
      return http.Response(
        jsonEncode({'success': true, 'station': _station()}),
        200,
      );
    });
    addTearDown(mock.close);

    final api = MonitoringStationApiClient(
      client: mock,
      baseUrl: 'http://127.0.0.1:8000',
    );
    final stations = await api.fetchStations();
    expect(stations, hasLength(2));
    expect(stations.first.name, 'DATA UJI Pos Pesisir');
    expect(stations.first.supportsWaterLevel, isTrue);
    expect(stations.first.supportsRainfall, isTrue);
    expect(stations.last.stationType, 'cctv');
    expect(stations.first.status, isNull);
    expect(stations.first.thresholdsCm, isNull);

    final detail = await api.fetchStationDetail('station-test');
    expect(detail.waterLevel?.value, 125.5);
    expect(detail.rainfall?.value, 4);
    expect(detail.waterLevelHistory, hasLength(2));
    expect(detail.rainfallHistory, hasLength(2));
    expect(requests, hasLength(2));
  });

  test(
    'loads affected areas scoped to requested station, including empty',
    () async {
      final requests = <http.Request>[];
      final mock = MockClient((request) async {
        requests.add(request);
        return http.Response(
          jsonEncode({
            'success': true,
            'areas': [
              {
                'id': 9,
                'station_id': 'station-abc',
                'area_name': 'DATA UJI wilayah',
                'condition_description': 'DATA UJI kondisi dari admin',
                'source_name': 'DATA UJI sumber',
                'updated_at': '2026-10-28T10:15:00+07:00',
              },
            ],
          }),
          200,
        );
      });
      addTearDown(mock.close);
      final api = MonitoringStationApiClient(client: mock);

      final areas = await api.fetchAffectedAreas('station-abc');
      expect(requests.single.url.path, '/api/stations/affected-areas.php');
      expect(requests.single.url.queryParameters, {
        'station_id': 'station-abc',
      });
      expect(areas.single.areaName, 'DATA UJI wilayah');
      expect(
        areas.single.updatedAt,
        DateTime.parse('2026-10-28T10:15:00+07:00'),
      );
    },
  );

  test('returns empty affected area list when no admin entry exists', () async {
    final mock = MockClient(
      (_) async =>
          http.Response(jsonEncode({'success': true, 'areas': []}), 200),
    );
    addTearDown(mock.close);
    expect(
      await MonitoringStationApiClient(client: mock)
          .fetchAffectedAreas('station-empty'),
      isEmpty,
    );
  });

  test('surfaces the public API error message and HTTP status', () async {
    final mock = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'success': false,
          'message': 'Daftar pos sedang tidak tersedia.',
        }),
        500,
      ),
    );
    addTearDown(mock.close);
    final api = MonitoringStationApiClient(client: mock);

    await expectLater(
      api.fetchStations(),
      throwsA(
        isA<MonitoringStationApiException>()
            .having((error) => error.statusCode, 'statusCode', 500)
            .having(
              (error) => error.message,
              'message',
              'Daftar pos sedang tidak tersedia.',
            ),
      ),
    );
  });

  test(
    'rejects invalid server coordinates and unknown station types',
    () async {
      for (final invalid in [
        {..._station(), 'latitude': 91},
        {..._station(), 'longitude': 181},
        {..._station(), 'station_type': 'unknown'},
      ]) {
        final mock = MockClient(
          (_) async => http.Response(
            jsonEncode({
              'success': true,
              'stations': [invalid],
            }),
            200,
          ),
        );
        final api = MonitoringStationApiClient(client: mock);
        await expectLater(
          api.fetchStations(),
          throwsA(isA<MonitoringStationApiException>()),
        );
        mock.close();
      }
    },
  );

  test(
    'rejects a detail response whose ID differs from the requested ID',
    () async {
      final mock = MockClient(
        (_) async => http.Response(
          jsonEncode({
            'success': true,
            'station': _station(id: 'station-other'),
          }),
          200,
        ),
      );
      addTearDown(mock.close);
      final api = MonitoringStationApiClient(client: mock);

      await expectLater(
        api.fetchStationDetail('station-requested'),
        throwsA(isA<MonitoringStationApiException>()),
      );
    },
  );
}
