import 'dart:convert';

import 'package:banjir_sumbar/screens/alerts_screen.dart';
import 'package:banjir_sumbar/services/alert_api_client.dart';
import 'package:banjir_sumbar/services/monitoring_station_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('shows a clear empty state when no admin alert is published', (
    tester,
  ) async {
    final alertClient = MockClient(
      (_) async =>
          http.Response(jsonEncode({'success': true, 'alerts': []}), 200),
    );
    final stationClient = MockClient(
      (_) async =>
          http.Response(jsonEncode({'success': true, 'stations': []}), 200),
    );
    addTearDown(alertClient.close);
    addTearDown(stationClient.close);
    await tester.pumpWidget(
      MaterialApp(
        home: AlertsScreen(
          apiClient: AlertApiClient(client: alertClient),
          stationApiClient: MonitoringStationApiClient(client: stationClient),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('alerts-empty')), findsOneWidget);
    expect(find.byKey(const Key('alerts-open-station-status')), findsOneWidget);
  });

  testWidgets('shows loading failure and retry affordance', (tester) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({'success': false, 'message': 'Koneksi gagal.'}),
        503,
      ),
    );
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: AlertsScreen(
          apiClient: AlertApiClient(client: client),
          stationApiClient: MonitoringStationApiClient(client: client),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('alerts-error')), findsOneWidget);
    expect(find.byKey(const Key('alerts-retry')), findsOneWidget);
  });
}
