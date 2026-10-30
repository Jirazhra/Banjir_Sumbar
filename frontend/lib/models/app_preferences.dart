import 'package:flutter/material.dart';

enum AppThemePreference { system, light, dark }

extension AppThemePreferenceValue on AppThemePreference {
  ThemeMode get themeMode => switch (this) {
    AppThemePreference.system => ThemeMode.system,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.dark => ThemeMode.dark,
  };

  String get label => switch (this) {
    AppThemePreference.system => 'Ikuti sistem',
    AppThemePreference.light => 'Terang',
    AppThemePreference.dark => 'Gelap',
  };
}

class AppPreferences {
  const AppPreferences({
    this.alertWarning = false,
    this.alertExtremeRain = false,
    this.monitoredStationIds = const [],
    this.automaticLocation = false,
    this.primaryRegion = 'Seluruh Sumatra Barat',
    this.weatherLocationCode = '13.71.01.1001',
    this.weatherLocationName = 'Belakang Pondok, Padang Selatan, Kota Padang',
    this.theme = AppThemePreference.light,
    this.language = 'Indonesia',
  });

  final bool alertWarning;
  final bool alertExtremeRain;
  final List<String> monitoredStationIds;
  final bool automaticLocation;
  final String primaryRegion;
  final String weatherLocationCode;
  final String weatherLocationName;
  final AppThemePreference theme;
  final String language;

  AppPreferences copyWith({
    bool? alertWarning,
    bool? alertExtremeRain,
    List<String>? monitoredStationIds,
    bool? automaticLocation,
    String? primaryRegion,
    String? weatherLocationCode,
    String? weatherLocationName,
    AppThemePreference? theme,
    String? language,
  }) => AppPreferences(
    alertWarning: alertWarning ?? this.alertWarning,
    alertExtremeRain: alertExtremeRain ?? this.alertExtremeRain,
    monitoredStationIds: monitoredStationIds ?? this.monitoredStationIds,
    automaticLocation: automaticLocation ?? this.automaticLocation,
    primaryRegion: primaryRegion ?? this.primaryRegion,
    weatherLocationCode: weatherLocationCode ?? this.weatherLocationCode,
    weatherLocationName: weatherLocationName ?? this.weatherLocationName,
    theme: theme ?? this.theme,
    language: language ?? this.language,
  );

  Map<String, Object?> toJson() => {
    'alertWarning': alertWarning,
    'alertExtremeRain': alertExtremeRain,
    'monitoredStationIds': monitoredStationIds,
    'automaticLocation': automaticLocation,
    'primaryRegion': primaryRegion,
    'weatherLocationCode': weatherLocationCode,
    'weatherLocationName': weatherLocationName,
    'theme': theme.name,
    'language': language,
  };

  factory AppPreferences.fromJson(Map<String, Object?> json) {
    final themeName = json['theme'];
    final theme =
        AppThemePreference.values
            .where((value) => value.name == themeName)
            .firstOrNull ??
        AppThemePreference.light;
    final ids = json['monitoredStationIds'];
    return AppPreferences(
      alertWarning: json['alertWarning'] as bool? ?? false,
      alertExtremeRain: json['alertExtremeRain'] as bool? ?? false,
      monitoredStationIds: ids is List
          ? ids.whereType<String>().toList()
          : const [],
      automaticLocation: json['automaticLocation'] as bool? ?? false,
      primaryRegion:
          json['primaryRegion'] as String? ?? 'Seluruh Sumatra Barat',
      weatherLocationCode:
          json['weatherLocationCode'] as String? ?? '13.71.01.1001',
      weatherLocationName:
          json['weatherLocationName'] as String? ??
          'Belakang Pondok, Padang Selatan, Kota Padang',
      theme: theme,
      language: 'Indonesia',
    );
  }
}

const westSumatraRegions = <String>[
  'Seluruh Sumatra Barat',
  'Kabupaten Agam',
  'Kabupaten Dharmasraya',
  'Kabupaten Kepulauan Mentawai',
  'Kabupaten Lima Puluh Kota',
  'Kabupaten Padang Pariaman',
  'Kabupaten Pasaman',
  'Kabupaten Pasaman Barat',
  'Kabupaten Pesisir Selatan',
  'Kabupaten Sijunjung',
  'Kabupaten Solok',
  'Kabupaten Solok Selatan',
  'Kabupaten Tanah Datar',
  'Kota Padang',
  'Kota Padang Panjang',
  'Kota Pariaman',
  'Kota Payakumbuh',
  'Kota Sawahlunto',
  'Kota Solok',
  'Kota Bukittinggi',
];
