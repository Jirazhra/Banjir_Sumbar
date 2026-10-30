import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:banjir_sumbar/main.dart';
import 'package:banjir_sumbar/models/app_preferences.dart';
import 'package:banjir_sumbar/services/app_preferences_repository.dart';
import 'package:banjir_sumbar/screens/settings_screen.dart';
import 'package:banjir_sumbar/screens/contact_screen.dart';
import 'package:banjir_sumbar/models/important_contact.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _station() => {
  'id': 'station-bukittinggi-02',
  'name': 'Pos AWLR Guguk Panjang',
  'area': 'Kota Bukittinggi',
  'station_type': 'awlr',
  'latitude': -0.3,
  'longitude': 100.3,
  'status': null,
  'thresholds_cm': null,
  'latest_water_level': null,
  'latest_rainfall': null,
  'water_level_history_24h': [],
  'rainfall_history_24h': [],
};

void main() {
  Future<void> openHome(
    WidgetTester tester, {
    MonitoringStationApiClient? monitoringStationApiClient,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      BanjirSumbarApp(
        monitoringStationApiClient: monitoringStationApiClient,
        alertApiClient: AlertApiClient(
          client: MockClient(
            (_) async =>
                http.Response(jsonEncode({'success': true, 'alerts': []}), 200),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
  }

  testWidgets('pengaturan menyimpan switch dan menerapkan mode tema', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await openHome(tester);
    await tester.tap(find.byKey(const Key('home-settings')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('setting-alert-warning')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Notifikasi belum aktif'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('settings-list')),
      const Offset(0, -350),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('setting-theme')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('theme-dark')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    final restored = AppPreferencesController(SharedAppPreferencesRepository());
    await restored.initialized;
    expect(restored.value.alertWarning, isTrue);
    expect(restored.value.theme, AppThemePreference.dark);
    restored.dispose();
  });

  testWidgets(
    'lokasi otomatis baru meminta izin saat diaktifkan dan mempertahankan pilihan manual',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppPreferencesController(
        SharedAppPreferencesRepository(),
      );
      await controller.initialized;
      final permission = _UnavailableLocationPermission();
      await tester.pumpWidget(
        MaterialApp(
          home: AppPreferencesScope(
            controller: controller,
            child: SettingsScreen(locationPermissionService: permission),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(permission.requests, 0);
      await tester.tap(find.byKey(const Key('setting-automatic-location')));
      await tester.pumpAndSettle();
      expect(permission.requests, 1);
      expect(controller.value.automaticLocation, isFalse);
      expect(
        find.textContaining('tetap dapat memilih wilayah secara manual'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 5));
      await tester.drag(
        find.byKey(const Key('settings-list')),
        const Offset(0, -220),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('setting-primary-region')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('primary-region-Kota Bukittinggi')),
      );
      await tester.tap(
        find.byKey(const Key('primary-region-Kota Bukittinggi')),
      );
      await tester.pumpAndSettle();
      expect(controller.value.primaryRegion, 'Kota Bukittinggi');
      controller.dispose();
    },
  );

  testWidgets(
    'preferensi wilayah mengalir ke Status Siaga tanpa prakiraan cuaca contoh',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final mock = MockClient((request) async {
        if (request.url.path == '/api/stations.php') {
          return http.Response(
            jsonEncode({
              'success': true,
              'stations': [_station()],
            }),
            200,
          );
        }
        return http.Response(
          jsonEncode({'success': true, 'station': _station()}),
          200,
        );
      });
      addTearDown(mock.close);
      await openHome(
        tester,
        monitoringStationApiClient: MonitoringStationApiClient(
          client: mock,
          baseUrl: 'http://127.0.0.1:8001',
        ),
      );
      await tester.tap(find.byKey(const Key('home-settings')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('setting-primary-region')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('primary-region-Kota Padang')),
      );
      await tester.tap(
        find.byKey(const Key('primary-region-Kota Bukittinggi')),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('setting-monitored-stations')));
      await tester.pumpAndSettle();
      expect(
        find.text('Kota Bukittinggi • Pos AWLR Guguk Panjang'),
        findsOneWidget,
      );
      expect(find.textContaining('Pos 0'), findsNothing);
      await tester.tap(
        find.byKey(const Key('monitored-station-bukittinggi-02')),
      );
      await tester.tap(find.byKey(const Key('save-monitored-stations')));
      await tester.pumpAndSettle();
      final restored = AppPreferencesController(
        SharedAppPreferencesRepository(),
      );
      await restored.initialized;
      expect(restored.value.monitoredStationIds, ['station-bukittinggi-02']);
      restored.dispose();
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining(
          'Kota Bukittinggi • Pos AWLR Guguk Panjang · Status belum tersedia',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('open-warning-status')));
      await tester.pumpAndSettle();
      expect(find.textContaining('DATA SIMULASI'), findsNothing);
      expect(
        find.byKey(const Key('live-station-detail-refresh')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('live-station-detail-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-alerts')));
      await tester.pumpAndSettle();
      expect(find.text('Peringatan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('alerts-open-station-status')));
      await tester.pumpAndSettle();
      expect(find.text('Status Siaga'), findsOneWidget);
      await tester.tap(find.byKey(const Key('warning-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(find.text('Status Siaga'), findsOneWidget);
      await tester.tap(find.byKey(const Key('warning-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('alerts-back')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const Key('open-weather-forecast')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const Key('open-weather-forecast')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('forecast-error')), findsOneWidget);
      expect(find.textContaining('SIMULASI'), findsNothing);
      await tester.tap(find.byKey(const Key('forecast-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(find.text('Prakiraan Cuaca'), findsOneWidget);
    },
  );

  testWidgets(
    'kontak resmi dibedakan menurut instansi dan roda gigi tidak menumpuk Pengaturan',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await openHome(tester);
      await tester.tap(find.byKey(const Key('home-settings')));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const Key('settings-list')),
        const Offset(0, -700),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-open-contacts')));
      await tester.pumpAndSettle();

      expect(find.text('Kontak Penting'), findsOneWidget);
      expect(
        find.byKey(const Key('important-contact-pcc-112-padang')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('important-contact-bpbd-padang')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('important-contact-sdabk-sumbar')),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.byKey(const Key('important-contact-diskominfotik-sumbar')),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('important-contact-diskominfotik-sumbar')),
        findsOneWidget,
      );
      expect(find.text('Pemerintah Provinsi Sumatera Barat'), findsOneWidget);
      expect(
        find.text(
          'Dinas Komunikasi, Informatika dan Statistik Provinsi Sumatera Barat',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('24 Oktober 2026'), findsWidgets);

      await tester.tap(find.byKey(const Key('contacts-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings-gear')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings-back')));
      await tester.pumpAndSettle();
      expect(find.text('Kontak Penting'), findsOneWidget);
      await tester.tap(find.byKey(const Key('contacts-back')));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('settings-open-feedback')),
      );
      await tester.tap(find.byKey(const Key('settings-open-feedback')));
      await tester.pumpAndSettle();
      expect(find.textContaining('backend belum tersedia'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('feedback-subject')),
        'Saran simulasi',
      );
      await tester.enterText(
        find.byKey(const Key('feedback-message')),
        'Periksa fitur wilayah.',
      );
      await tester.tap(find.byKey(const Key('feedback-submit')));
      await tester.pumpAndSettle();
      expect(
        find.text('Saran belum dapat dikirim; layanan server belum tersedia.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('feedback-back')));
      await tester.pumpAndSettle();

      await tester.pump(const Duration(seconds: 5));
      await tester.drag(
        find.byKey(const Key('settings-list')),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('settings-open-about')));
      await tester.tap(find.byKey(const Key('settings-open-about')));
      await tester.pumpAndSettle();
      expect(find.textContaining('kebutuhan pembelajaran'), findsOneWidget);
      expect(
        find.text('Kabupaten dan kota di Provinsi Sumatra Barat.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'kontak membuka dialer, email dan Instagram serta dapat disalin',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      const launcher = MethodChannel('plugins.flutter.io/url_launcher');
      const platform = SystemChannels.platform;
      final opened = <String>[];
      final copied = <String>[];
      var appAvailable = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, (call) async {
            if (call.method == 'launch') {
              opened.add(call.arguments['url'] as String);
            }
            return appAvailable;
          });
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              copied.add((call.arguments as Map)['text'] as String);
            }
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(launcher, null),
      );
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(platform, null),
      );

      await tester.pumpWidget(const MaterialApp(home: ContactScreen()));
      await tester.pumpAndSettle();
      for (final id in const [
        'pcc-112-padang',
        'bpbd-padang',
        'sdabk-sumbar',
        'diskominfotik-sumbar',
      ]) {
        final tile = find.byKey(Key('important-contact-$id'));
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(tile);
        await tester.pumpAndSettle();
      }
      expect(opened, [
        'tel:112',
        'tel:0751778775',
        'mailto:sdabk@sumbarprov.go.id',
        'https://www.instagram.com/kominfosumbar/',
      ]);

      for (final id in const [
        'pcc-112-padang',
        'bpbd-padang',
        'sdabk-sumbar',
        'diskominfotik-sumbar',
      ]) {
        final copy = find.byKey(Key('copy-contact-$id'));
        await tester.ensureVisible(copy);
        await tester.pumpAndSettle();
        await tester.tap(copy);
        await tester.pumpAndSettle();
      }
      expect(copied, [
        '112',
        '(0751) 778775',
        'sdabk@sumbarprov.go.id',
        '@kominfosumbar',
      ]);
      appAvailable = false;
      final phone = find.byKey(const Key('important-contact-pcc-112-padang'));
      await tester.ensureVisible(phone);
      await tester.pumpAndSettle();
      await tester.tap(phone);
      await tester.pumpAndSettle();
      expect(
        find.text('Aplikasi untuk membuka kontak ini tidak tersedia.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Salin').last);
      await tester.pumpAndSettle();
      expect(copied.last, '112');
      expect(
        ImportantContactDirectory.contacts
            .map((contact) => contact.id)
            .toSet()
            .length,
        4,
      );
    },
  );
}

class _UnavailableLocationPermission implements LocationPermissionService {
  int requests = 0;
  @override
  Future<bool> requestForAutomaticLocation() async {
    requests++;
    return false;
  }
}
