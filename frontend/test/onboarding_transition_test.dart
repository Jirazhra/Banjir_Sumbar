import 'dart:async';

import 'package:banjir_sumbar/screens/onboarding_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/evacuation_location_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:banjir_sumbar/services/news_api_client.dart';
import 'package:banjir_sumbar/services/weather_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final pendingResponses = <Completer<http.Response>>[];

  Widget app() {
    MockClient waitingClient() => MockClient((_) {
      final response = Completer<http.Response>();
      pendingResponses.add(response);
      return response.future;
    });

    return MaterialApp(
      home: OnboardingScreen(
        newsApiClient: NewsApiClient(client: waitingClient()),
        alertApiClient: AlertApiClient(client: waitingClient()),
        weatherApiClient: WeatherApiClient(client: waitingClient()),
        monitoringStationApiClient: MonitoringStationApiClient(
          client: waitingClient(),
        ),
        evacuationLocationApiClient: EvacuationLocationApiClient(
          client: waitingClient(),
        ),
      ),
    );
  }

  Future<void> setViewport(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  Future<void> finishRequests(WidgetTester tester) async {
    for (final response in pendingResponses) {
      if (!response.isCompleted) response.complete(http.Response('{}', 503));
    }
    pendingResponses.clear();
    await tester.pumpAndSettle();
  }

  testWidgets('Lewati menampilkan logo singkat lalu membuka Beranda', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures();
    await setViewport(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(
      MediaQuery.disableAnimationsOf(
        tester.element(find.byType(OnboardingScreen)),
      ),
      isFalse,
    );

    await tester.tap(find.text('Lewati'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('opening-logo')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-greeting')), findsOneWidget);
    await finishRequests(tester);
  });

  testWidgets('pengurangan animasi melewati transisi logo', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await setViewport(tester);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lewati'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('opening-transition')), findsNothing);
    expect(find.byKey(const Key('home-greeting')), findsOneWidget);
    await finishRequests(tester);
  });
}
