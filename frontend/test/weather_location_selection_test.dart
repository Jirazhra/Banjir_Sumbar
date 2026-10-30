import 'dart:convert';

import 'package:banjir_sumbar/models/app_preferences.dart';
import 'package:banjir_sumbar/screens/prakiraan_cuaca_screen.dart';
import 'package:banjir_sumbar/services/app_preferences_repository.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemoryPreferences implements AppPreferencesRepository {
  AppPreferences saved = const AppPreferences();

  @override
  Future<AppPreferences> load() async => saved;

  @override
  Future<void> save(AppPreferences preferences) async {
    saved = preferences;
  }
}

void main() {
  testWidgets(
    'parent changes clear children and unavailable forecast loads only selected village',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final forecastCodes = <String>[];
      final client = MockClient((request) async {
        final query = request.url.queryParameters;
        if (request.url.path.endsWith('weather-locations.php')) {
          if (query.containsKey('code')) {
            final code = query['code'];
            final agam = code == '13.06.01.2001';
            return http.Response(
              jsonEncode({
                'success': true,
                'hierarchy': agam
                    ? [
                        {
                          'code': '13.06',
                          'name': 'Kabupaten Agam',
                          'level': 'regency',
                          'parent_code': null,
                        },
                        {
                          'code': '13.06.01',
                          'name': 'Tanjung Mutiara',
                          'level': 'district',
                          'parent_code': '13.06',
                        },
                        {
                          'code': code,
                          'name': 'Tiku Selatan',
                          'level': 'village',
                          'parent_code': '13.06.01',
                        },
                      ]
                    : [
                        {
                          'code': '13.71',
                          'name': 'Kota Padang',
                          'level': 'city',
                          'parent_code': null,
                        },
                        {
                          'code': '13.71.01',
                          'name': 'Padang Selatan',
                          'level': 'district',
                          'parent_code': '13.71',
                        },
                        {
                          'code': '13.71.01.1001',
                          'name': 'Belakang Pondok',
                          'level': 'village',
                          'parent_code': '13.71.01',
                        },
                      ],
              }),
              200,
            );
          }
          final parent = query['parent_code'];
          final locations = switch (parent) {
            null => [
              {
                'code': '13.71',
                'name': 'Kota Padang',
                'level': 'city',
                'parent_code': null,
              },
              {
                'code': '13.06',
                'name': 'Kabupaten Agam',
                'level': 'regency',
                'parent_code': null,
              },
            ],
            '13.71' => [
              {
                'code': '13.71.01',
                'name': 'Padang Selatan',
                'level': 'district',
                'parent_code': '13.71',
              },
            ],
            '13.06' => [
              {
                'code': '13.06.01',
                'name': 'Tanjung Mutiara',
                'level': 'district',
                'parent_code': '13.06',
              },
            ],
            '13.71.01' => [
              {
                'code': '13.71.01.1001',
                'name': 'Belakang Pondok',
                'level': 'village',
                'parent_code': '13.71.01',
              },
            ],
            '13.06.01' => [
              {
                'code': '13.06.01.2001',
                'name': 'Tiku Selatan',
                'level': 'village',
                'parent_code': '13.06.01',
              },
            ],
            _ => <Map<String, Object?>>[],
          };
          return http.Response(
            jsonEncode({'success': true, 'locations': locations}),
            200,
          );
        }

        final code = request.url.queryParameters['code']!;
        forecastCodes.add(code);
        return http.Response(
          jsonEncode({
            'success': false,
            'message': 'BMKG belum menyediakan prakiraan untuk desa/kelurahan yang dipilih.',
          }),
          404,
        );
      });
      addTearDown(client.close);
      final repository = _MemoryPreferences();
      final controller = AppPreferencesController(repository);

      await tester.pumpWidget(
        MaterialApp(
          home: AppPreferencesScope(
            controller: controller,
            child: Scaffold(
              body: PrakiraanCuacaScreen(
                apiClient: WeatherApiClient(
                  client: client,
                  baseUrl: 'http://127.0.0.1:8001',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(forecastCodes, ['13.71.01.1001']);

      await tester.tap(find.byKey(const Key('weather-city')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kabupaten Agam').last);
      await tester.pumpAndSettle();
      expect(forecastCodes, ['13.71.01.1001']);
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('weather-district')),
            )
            .initialValue,
        isNull,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('weather-village')),
            )
            .initialValue,
        isNull,
      );

      await tester.tap(find.byKey(const Key('weather-district')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tanjung Mutiara').last);
      await tester.pumpAndSettle();
      expect(forecastCodes, ['13.71.01.1001']);
      expect(
        tester
            .widget<DropdownButtonFormField<String>>(
              find.byKey(const Key('weather-village')),
            )
            .initialValue,
        isNull,
      );

      await tester.tap(find.byKey(const Key('weather-village')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tiku Selatan').last);
      await tester.pumpAndSettle();
      expect(forecastCodes, ['13.71.01.1001', '13.06.01.2001']);
      expect(controller.value.weatherLocationCode, '13.06.01.2001');
      expect(repository.saved.weatherLocationName, contains('Kabupaten Agam'));
      expect(
        find.text(
          'BMKG belum menyediakan prakiraan untuk desa/kelurahan yang dipilih.',
        ),
        findsOneWidget,
      );
    },
  );
}
