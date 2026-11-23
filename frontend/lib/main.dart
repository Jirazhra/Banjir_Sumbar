import 'package:flutter/material.dart';

import 'screens/onboarding_screen.dart';
import 'screens/report_screen.dart';
import 'models/app_preferences.dart';
import 'services/app_preferences_repository.dart';
import 'services/news_api_client.dart';
import 'services/alert_api_client.dart';
import 'services/weather_api_client.dart';
import 'services/monitoring_station_api_client.dart';
import 'services/evacuation_location_api_client.dart';
import 'screens/titik_evakuasi_screen.dart';
import 'theme/app_theme.dart';

void main() => runApp(const BanjirSumbarApp());

class BanjirSumbarApp extends StatefulWidget {
  const BanjirSumbarApp({
    super.key,
    this.preferencesRepository,
    this.reportLoader,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
  });

  final AppPreferencesRepository? preferencesRepository;
  final ReportListLoader? reportLoader;
  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;

  @override
  State<BanjirSumbarApp> createState() => _BanjirSumbarAppState();
}

class _BanjirSumbarAppState extends State<BanjirSumbarApp> {
  late final AppPreferencesController _settings;

  @override
  void initState() {
    super.initState();
    _settings = AppPreferencesController(
      widget.preferencesRepository ?? SharedAppPreferencesRepository(),
    );
    _settings.initialized;
  }

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _settings,
    builder: (context, _) => AppPreferencesScope(
      controller: _settings,
      child: MaterialApp(
        title: 'Peringatan Dini Banjir Sumatra Barat',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: _settings.value.theme.themeMode,
        home: OnboardingScreen(
          isWeb: const bool.fromEnvironment('SHOW_MOBILE', defaultValue: false)
              ? false
              : null,
          newsApiClient: widget.newsApiClient,
          alertApiClient: widget.alertApiClient,
          weatherApiClient: widget.weatherApiClient,
          monitoringStationApiClient: widget.monitoringStationApiClient,
          evacuationLocationApiClient: widget.evacuationLocationApiClient,
          evacuationOriginProvider: widget.evacuationOriginProvider,
        ),
        routes: {
          '/reports': (_) => ReportScreen(reportLoader: widget.reportLoader),
        },
      ),
    ),
  );
}
