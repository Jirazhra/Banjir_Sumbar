import 'dart:convert';

import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/screens/settings_screen.dart';
import 'package:banjir_sumbar/services/app_preferences_repository.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _station() => {
  'id': 'station-awlr-web-1',
  'name': 'Pos AWLR Sungai Batang Arau',
  'area': 'Kota Padang',
  'station_type': 'awlr',
  'latitude': -0.95,
  'longitude': 100.36,
  'status': null,
  'thresholds_cm': null,
  'latest_water_level': null,
  'latest_rainfall': null,
  'water_level_history_24h': [],
  'rainfall_history_24h': [],
};

class _Permission implements LocationPermissionService {
  _Permission(this.granted);
  final bool granted;
  int requests = 0;
  @override
  Future<bool> requestForAutomaticLocation() async {
    requests++;
    return granted;
  }
}

void main() {
  Future<AppPreferencesController> controller() async {
    final result = AppPreferencesController(SharedAppPreferencesRepository());
    await result.initialized;
    return result;
  }

  Future<void> mount(
    WidgetTester tester,
    AppPreferencesController settings, {
    MonitoringStationApiClient? stations,
    LocationPermissionService? permission,
    ValueChanged<String>? onNavigate,
    Size size = const Size(1440, 1000),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: AppPreferencesScope(
          controller: settings,
          child: SettingsWebScreen(
            monitoringStationApiClient: stations,
            locationPermissionService: permission,
            onNavigate: onNavigate ?? (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'shell Web, seluruh kelompok pengaturan, bantuan, dan footer tampil',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await controller();
      addTearDown(settings.dispose);
      final destinations = <String>[];
      await mount(tester, settings, onNavigate: destinations.add);

      expect(find.byKey(const Key('settings-web-screen')), findsOneWidget);
      expect(
        find.byKey(const Key('settings-web-sidebar-header')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('settings-web-logo')), findsOneWidget);
      expect(
        find.byKey(const Key('settings-web-nav-Pengaturan')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('settings-web-footer')), findsOneWidget);
      expect(find.text('Notifikasi'), findsOneWidget);
      expect(find.text('Lokasi'), findsOneWidget);
      expect(find.text('Preferensi'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-web-about')),
        280,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings-web-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(find.byKey(const Key('settings-web-about')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-web-about')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings-web-about-view')), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-web-back')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-web-contacts')),
        280,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings-web-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings-web-contacts')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-web-contacts')));
      await tester.pumpAndSettle();
      expect(destinations, ['Kontak Penting']);
      expect(find.byKey(const Key('settings-web-contacts-list')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'preferensi tersimpan dan lokasi otomatis hanya meminta izin saat diaktifkan',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final settings = await controller();
      addTearDown(settings.dispose);
      final permission = _Permission(false);
      await mount(
        tester,
        settings,
        permission: permission,
        size: const Size(390, 844),
      );

      expect(permission.requests, 0);
      await tester.tap(find.byKey(const Key('settings-web-alert-warning')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-web-automatic-location')),
        220,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings-web-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(
        find.byKey(const Key('settings-web-automatic-location')),
      );
      await tester.pumpAndSettle();
      expect(permission.requests, 1);
      expect(settings.value.automaticLocation, isFalse);
      await tester.scrollUntilVisible(
        find.byKey(const Key('settings-web-primary-region')),
        220,
        scrollable: find.descendant(
          of: find.byKey(const Key('settings-web-list')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.byKey(const Key('settings-web-primary-region')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('primary-region-Kota Bukittinggi')),
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(
        find.byKey(const Key('primary-region-Kota Bukittinggi')),
      );
      await tester.pumpAndSettle();

      final restored = AppPreferencesController(
        SharedAppPreferencesRepository(),
      );
      await restored.initialized;
      expect(restored.value.alertWarning, isTrue);
      expect(restored.value.primaryRegion, 'Kota Bukittinggi');
      expect(restored.value.automaticLocation, isFalse);
      restored.dispose();
      await tester.ensureVisible(
        find.byKey(const Key('settings-web-footer-contacts')),
      );
      expect(
        tester
            .getRect(find.byKey(const Key('settings-web-footer-contacts')))
            .bottom,
        lessThanOrEqualTo(844),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('pos pantauan memakai ID API dan tersimpan di preferensi', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await controller();
    addTearDown(settings.dispose);
    final mock = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'success': true,
          'stations': [_station()],
        }),
        200,
      ),
    );
    addTearDown(mock.close);
    await mount(
      tester,
      settings,
      stations: MonitoringStationApiClient(
        client: mock,
        baseUrl: 'https://example.test',
      ),
    );

    await tester.ensureVisible(
      find.byKey(const Key('settings-web-monitored-stations')),
    );
    await tester.tap(find.byKey(const Key('settings-web-monitored-stations')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('settings-web-monitored-station-awlr-web-1')),
      findsOneWidget,
    );
    await tester.tap(
      find.byKey(const Key('settings-web-monitored-station-awlr-web-1')),
    );
    await tester.tap(find.byKey(const Key('settings-web-save-stations')));
    await tester.pumpAndSettle();

    final restored = AppPreferencesController(SharedAppPreferencesRepository());
    await restored.initialized;
    expect(restored.value.monitoredStationIds, ['station-awlr-web-1']);
    restored.dispose();
    expect(find.text('1 pos dipilih'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('akses Login Administrator membuka layar login yang ada', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final settings = await controller();
    addTearDown(settings.dispose);
    await mount(tester, settings);
    final target = find.byKey(const Key('settings-web-admin-login'));
    final scrollable = find.descendant(
      of: find.byKey(const Key('settings-web-list')),
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(target, 260, scrollable: scrollable);
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(find.text('Login Admin'), findsOneWidget);
    expect(find.byKey(const Key('admin-email')), findsOneWidget);
    expect(find.byKey(const Key('admin-password')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
