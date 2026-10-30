import 'package:flutter/material.dart';

import '../screens/settings_screen.dart';
import 'monitoring_station_api_client.dart';

abstract final class SettingsNavigation {
  static void open(
    BuildContext context, {
    MonitoringStationApiClient? monitoringStationApiClient,
  }) {
    if (ModalRoute.of(context)?.settings.name == '/settings') return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/settings'),
        builder: (_) => SettingsScreen(
          monitoringStationApiClient: monitoringStationApiClient,
        ),
      ),
    );
  }
}
