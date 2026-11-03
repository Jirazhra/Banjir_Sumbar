import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/screens/onboarding_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  http.Client unavailableClient() => MockClient(
    (_) async =>
        http.Response('{"success":false,"message":"service unavailable"}', 503),
  );

  HomeWebScreen webHome() => HomeWebScreen(
    newsApiClient: NewsApiClient(client: unavailableClient()),
    alertApiClient: AlertApiClient(client: unavailableClient()),
    weatherApiClient: WeatherApiClient(client: unavailableClient()),
    monitoringStationApiClient: MonitoringStationApiClient(
      client: unavailableClient(),
    ),
  );

  testWidgets('homepage Web memiliki layout sidebar pada layar lebar', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: webHome()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-web-screen')), findsOneWidget);
    for (final title in const [
      'Beranda',
      'Prakiraan Cuaca',
      'Curah Hujan',
      'Status Siaga',
      'Titik Evakuasi',
      'Peta Stasiun',
      'Donasi dan Volunteer',
      'Laporan',
      'Pengaturan',
    ]) {
      expect(find.byKey(Key('home-web-nav-$title')), findsOneWidget);
    }
    expect(find.byKey(const Key('home-web-sidebar-header')), findsOneWidget);
    expect(find.byKey(const Key('home-web-weather-panel')), findsOneWidget);
    expect(find.byKey(const Key('home-web-rainfall-panel')), findsOneWidget);
    final headerLogo = tester.widget<Image>(
      find.byKey(const Key('home-web-logo')),
    );
    expect(
      (headerLogo.image as AssetImage).assetName,
      'assets/images/logo-transparant.png',
    );
    expect(headerLogo.fit, BoxFit.contain);
    expect(
      tester.getSize(find.byKey(const Key('home-web-sidebar-header'))).height,
      100,
    );
    expect(
      tester.getSize(find.byKey(const Key('home-web-footer'))).height,
      lessThan(145),
    );
    expect(find.textContaining('Sumatera Barat'), findsWidgets);
    expect(find.text('Peringatan belum berhasil dimuat.'), findsOneWidget);
  });

  testWidgets('footer tetap dapat dicapai dengan scroll pada layar sempit', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: webHome()));
    await tester.pumpAndSettle();

    final scroll = find.byKey(const Key('home-web-scroll'));
    final footer = find.byKey(const Key('home-web-footer'));
    final contactsButton = find.byKey(const Key('home-web-footer-contacts'));
    expect(find.descendant(of: scroll, matching: footer), findsOneWidget);
    expect(tester.getSize(footer).height, lessThan(420));

    await tester.ensureVisible(contactsButton);
    await tester.pumpAndSettle();
    expect(tester.getSize(contactsButton).height, greaterThanOrEqualTo(40));
    final buttonRect = tester.getRect(contactsButton);
    expect(buttonRect.top, greaterThanOrEqualTo(0));
    expect(buttonRect.bottom, lessThanOrEqualTo(844));
    await tester.tap(contactsButton);
  });

  testWidgets('homepage Web memakai menu ringkas pada lebar tablet', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: webHome()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-web-open-menu')), findsOneWidget);
    expect(find.byKey(const Key('home-web-nav-Beranda')), findsNothing);
    await tester.tap(find.byKey(const Key('home-web-open-menu')));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Curah Hujan'), findsOneWidget);
    expect(find.widgetWithText(ListTile, 'Pengaturan'), findsOneWidget);
  });

  testWidgets(
    'onboarding memilih Beranda Web dari flag platform, bukan lebar',
    (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      await tester.binding.setSurfaceSize(const Size(390, 1100));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          home: OnboardingScreen(
            isWeb: true,
            newsApiClient: NewsApiClient(client: unavailableClient()),
            alertApiClient: AlertApiClient(client: unavailableClient()),
            weatherApiClient: WeatherApiClient(client: unavailableClient()),
            monitoringStationApiClient: MonitoringStationApiClient(
              client: unavailableClient(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lewati'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home-web-screen')), findsOneWidget);
      expect(find.byKey(const Key('home-greeting')), findsNothing);
    },
  );

  testWidgets('onboarding mempertahankan Beranda Android saat Web mati', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await tester.binding.setSurfaceSize(const Size(390, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          isWeb: false,
          newsApiClient: NewsApiClient(client: unavailableClient()),
          alertApiClient: AlertApiClient(client: unavailableClient()),
          weatherApiClient: WeatherApiClient(client: unavailableClient()),
          monitoringStationApiClient: MonitoringStationApiClient(
            client: unavailableClient(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('Beranda')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-web-screen')), findsNothing);
  });
}
