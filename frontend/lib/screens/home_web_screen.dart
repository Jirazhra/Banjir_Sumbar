import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/admin_monitoring_station.dart';
import '../models/activity_document.dart';
import '../models/donation_campaign.dart';
import '../models/volunteer_program.dart';
import '../models/alert_announcement.dart';
import '../models/evacuation_location.dart';
import '../models/flood_report.dart';
import '../models/important_contact.dart';
import '../models/app_preferences.dart';
import '../models/news_article.dart';
import '../models/sitaba_station.dart';
import '../models/weather_forecast.dart';
import '../services/alert_api_client.dart';
import '../services/admin_auth_client.dart';
import '../services/app_preferences_repository.dart';
import '../services/activity_api_client.dart';
import '../services/donation_api_client.dart';
import '../services/volunteer_api_client.dart';
import '../services/evacuation_location_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/news_api_client.dart';
import '../services/admin_map_location_provider.dart';
import '../services/report_api_client.dart';
import '../services/report_photo_picker.dart';
import '../services/report_service.dart';
import '../services/donation_service.dart';
import '../services/sitaba_station_api_client.dart';
import '../services/weather_api_client.dart';
import '../theme/app_theme.dart';
import '../utils/sitaba_station_presentation.dart';
import '../utils/currency_format.dart';
import '../widgets/important_contact_tile.dart';
import '../widgets/report_location_map.dart';
import 'detail_pos_screen.dart';
import 'admin_auth_screen.dart';
import 'news_list_screen.dart';
import 'prakiraan_cuaca_screen.dart';
import 'report_screen.dart';
import 'settings_screen.dart'
    show LocationPermissionService, DeviceLocationPermissionService;
import 'sitaba_detail_pos_screen.dart';
import 'titik_evakuasi_screen_v2.dart';

part 'status_siaga_web_screen.dart';
part 'titik_evakuasi_web_screen.dart';
part 'report_web_screen.dart';
part 'donation_volunteer_web_screen.dart';
part 'settings_web_screen.dart';
part 'contact_web_screen.dart';
part 'prakiraan_cuaca_web_screen.dart';

class HomeWebScreen extends StatefulWidget {
  const HomeWebScreen({
    super.key,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.sitabaStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
    this.reportApiClient,
    this.reportLoader,
    this.reportSubmitter,
    this.reportPhotoPicker,
    this.reportEventTimePicker,
    this.reportLocationProvider,
    this.donationApiClient,
    this.volunteerApiClient,
    this.activityApiClient,
    this.settingsLocationPermissionService,
  });

  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final SitabaStationApiClient? sitabaStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;
  final ReportApiClient? reportApiClient;
  final ReportListLoader? reportLoader;
  final ReportSubmitter? reportSubmitter;
  final ReportPhotoPicker? reportPhotoPicker;
  final ReportEventTimePicker? reportEventTimePicker;
  final AdminMapLocationProvider? reportLocationProvider;
  final DonationApiClient? donationApiClient;
  final VolunteerApiClient? volunteerApiClient;
  final ActivityApiClient? activityApiClient;
  final LocationPermissionService? settingsLocationPermissionService;

  @override
  State<HomeWebScreen> createState() => _HomeWebScreenState();
}

class _HomeWebScreenState extends State<HomeWebScreen> {
  static const _sidebarColor = Color(0xFFD3E8FA);
  static const _panelColor = Color(0xFFBCD7F2);
  static const _lineColor = Color(0xFF91AFCB);
  static const _westSumatraBounds = _GeoBounds(
    south: -3.5,
    north: 0.8,
    west: 98.0,
    east: 102.5,
  );

  late final NewsApiClient _newsApi = widget.newsApiClient ?? NewsApiClient();
  late final AlertApiClient _alertApi =
      widget.alertApiClient ?? AlertApiClient();
  late final WeatherApiClient _weatherApi =
      widget.weatherApiClient ?? WeatherApiClient();
  late final MonitoringStationApiClient _stationApi =
      widget.monitoringStationApiClient ?? MonitoringStationApiClient();
  late final SitabaStationApiClient _sitabaApi =
      widget.sitabaStationApiClient ?? SitabaStationApiClient();
  final _searchController = TextEditingController();

  List<AlertAnnouncement> _alerts = const [];
  List<AdminMonitoringStation> _stations = const [];
  List<SitabaStation> _sitabaStations = const [];
  bool _sitabaLoading = true;
  String? _sitabaError;
  List<NewsArticle> _news = const [];
  WeatherForecastResponse? _weather;
  String? _alertError;
  String? _stationError;
  String? _newsError;
  String? _weatherError;
  String? _weatherCode;
  bool _alertsLoading = true;
  bool _stationsLoading = true;
  bool _newsLoading = true;
  bool _weatherLoading = true;
  bool _showAllRainfall = true;

  static const _navigation = <_HomeDestination>[
    _HomeDestination('Beranda', Icons.home_outlined),
    _HomeDestination('Prakiraan Cuaca', Icons.cloud_outlined),
    _HomeDestination('Curah Hujan', Icons.water_drop_outlined),
    _HomeDestination('Status Siaga', Icons.warning_amber_rounded),
    _HomeDestination('Titik Evakuasi', Icons.home_work_outlined),
    _HomeDestination('Peta Stasiun', Icons.map_outlined),
    _HomeDestination('Donasi dan Volunteer', Icons.volunteer_activism_outlined),
    _HomeDestination('Laporan', Icons.assignment_outlined),
    _HomeDestination('Pengaturan', Icons.settings_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _loadAlerts();
    _loadStations();
    _loadSitabaStations();
    _loadNews();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code =
        AppPreferencesScope.maybeOf(context)?.value.weatherLocationCode ??
        '13.71.01.1001';
    if (_weatherCode != code) {
      _weatherCode = code;
      _loadWeather(code);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAlerts() async {
    setState(() {
      _alertsLoading = true;
      _alertError = null;
    });
    try {
      final alerts = await _alertApi.fetchPublished();
      if (!mounted) return;
      setState(() {
        _alerts = alerts.where((item) => item.isActive).toList();
        _alertsLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _alertError = 'Peringatan belum berhasil dimuat.';
        _alertsLoading = false;
      });
    }
  }

  Future<void> _loadStations() async {
    setState(() {
      _stationsLoading = true;
      _stationError = null;
    });
    try {
      final stations = await _stationApi.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = stations
            .where(
              (station) => _westSumatraBounds.contains(
                station.latitude,
                station.longitude,
              ),
            )
            .toList();
        _stationsLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _stationError = 'Data pos belum berhasil dimuat.';
        _stationsLoading = false;
      });
    }
  }

  Future<void> _loadSitabaStations() async {
    try {
      final response = await _sitabaApi.fetchStations();
      if (!mounted) return;
      setState(() {
        _sitabaStations = response.stations;
        _sitabaLoading = false;
        _sitabaError = null;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _sitabaLoading = false;
        _sitabaError = 'Ringkasan status siaga belum dapat dimuat.';
      });
    }
  }

  Future<void> _loadNews() async {
    setState(() {
      _newsLoading = true;
      _newsError = null;
    });
    try {
      final articles = await _newsApi.fetchPublished();
      if (!mounted) return;
      setState(() {
        _news = articles;
        _newsLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _newsError = 'Berita belum berhasil dimuat.';
        _newsLoading = false;
      });
    }
  }

  Future<void> _loadWeather(String code) async {
    setState(() {
      _weatherLoading = true;
      _weatherError = null;
    });
    try {
      final response = await _weatherApi.fetchForecast(code);
      if (!mounted || _weatherCode != code) return;
      setState(() {
        _weather = response;
        _weatherLoading = false;
      });
    } on Object {
      if (!mounted || _weatherCode != code) return;
      setState(() {
        _weather = null;
        _weatherError = 'Prakiraan cuaca belum berhasil dimuat.';
        _weatherLoading = false;
      });
    }
  }

  void _openDestination(BuildContext context, String title, {String? stationId}) {
    switch (title) {
      case 'Beranda':
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      case 'Curah Hujan':
        _push(
          context,
          CurahHujanWebScreen(
            monitoringStationApiClient: widget.monitoringStationApiClient,
            onNavigate: (destination) => _openDestination(context, destination),
          ),
        );
      case 'Status Siaga':
        _push(
          context,
          StatusSiagaWebScreen(
            sitabaClient: widget.sitabaStationApiClient,
            initialStationId: stationId,
            newsApiClient: widget.newsApiClient,
            alertApiClient: widget.alertApiClient,
            weatherApiClient: widget.weatherApiClient,
            monitoringStationApiClient: widget.monitoringStationApiClient,
            evacuationLocationApiClient: widget.evacuationLocationApiClient,
            evacuationOriginProvider: widget.evacuationOriginProvider,
            reportApiClient: widget.reportApiClient,
            reportLoader: widget.reportLoader,
            reportSubmitter: widget.reportSubmitter,
            reportPhotoPicker: widget.reportPhotoPicker,
            reportEventTimePicker: widget.reportEventTimePicker,
            reportLocationProvider: widget.reportLocationProvider,
            donationApiClient: widget.donationApiClient,
            volunteerApiClient: widget.volunteerApiClient,
            activityApiClient: widget.activityApiClient,
            settingsLocationPermissionService:
                widget.settingsLocationPermissionService,
          ),
        );
      case 'Peta Stasiun':
        _push(
          context,
          PetaStasiunWebScreen(
            monitoringStationApiClient: widget.monitoringStationApiClient,
            sitabaStationApiClient: widget.sitabaStationApiClient,
            onNavigate: (title) => _openDestination(context, title),
          ),
        );
      case 'Titik Evakuasi':
        _push(
          context,
          TitikEvakuasiWebScreen(
            apiClient: widget.evacuationLocationApiClient,
            originProvider:
                widget.evacuationOriginProvider ??
                const DeviceEvacuationOriginProvider(),
            onNavigate: (destination) => _openDestination(context, destination),
          ),
        );
      case 'Donasi dan Volunteer':
      case 'Donasi & volunteer':
        _push(
          context,
          DonationVolunteerWebScreen(
            donationApiClient: widget.donationApiClient,
            volunteerApiClient: widget.volunteerApiClient,
            activityApiClient: widget.activityApiClient,
            onNavigate: (destination) => _openDestination(context, destination),
          ),
        );
      case 'Laporan':
        _push(
          context,
          ReportWebScreen(
            apiClient: widget.reportApiClient,
            reportLoader: widget.reportLoader,
            submitter: widget.reportSubmitter,
            photoPicker: widget.reportPhotoPicker,
            eventTimePicker: widget.reportEventTimePicker,
            locationProvider: widget.reportLocationProvider,
            onNavigate: (destination) => _openDestination(context, destination),
          ),
        );
      case 'Pengaturan':
        _push(
          context,
          SettingsWebScreen(
            monitoringStationApiClient: widget.monitoringStationApiClient,
            locationPermissionService: widget.settingsLocationPermissionService,
            onNavigate: (destination) => _openDestination(context, destination),
          ),
        );
      case 'Prakiraan Cuaca':
        _push(
          context,
          PrakiraanCuacaWebScreen(
            apiClient: widget.weatherApiClient,
            onNavigate: (destination) {
              if (destination == 'Beranda') {
                Navigator.of(context).popUntil((route) => route.isFirst);
              } else {
                _openDestination(context, destination);
              }
            },
          ),
        );
      case 'Berita':
        _push(context, NewsListScreen(apiClient: _newsApi));
      case 'Kontak Penting':
        _push(
          context,
          ContactWebScreen(
            onNavigate: (destination) =>
                _openDestination(context, destination),
          ),
        );
    }
  }

  void _push(BuildContext context, Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _submitSearch(String query) {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return;
    final destination = switch (true) {
      _ when value.contains('hujan') || value.contains('curah') =>
        'Curah Hujan',
      _ when value.contains('siaga') || value.contains('peringatan') =>
        'Status Siaga',
      _ when value.contains('stasiun') || value.contains('peta') =>
        'Peta Stasiun',
      _ when value.contains('evakuasi') || value.contains('posko') =>
        'Titik Evakuasi',
      _
          when value.contains('donasi') ||
              value.contains('relawan') ||
              value.contains('volunteer') =>
        'Donasi dan Volunteer',
      _ when value.contains('lapor') => 'Laporan',
      _ when value.contains('pengaturan') || value.contains('setelan') =>
        'Pengaturan',
      _ when value.contains('cuaca') || value.contains('prakiraan') =>
        'Prakiraan Cuaca',
      _ when value.contains('berita') || value.contains('kabar') => 'Berita',
      _ when value.contains('kontak') || value.contains('telepon') =>
        'Kontak Penting',
      _ => null,
    };
    if (destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu atau informasi tidak ditemukan.')),
      );
      return;
    }
    _searchController.clear();
    _openDestination(context, destination);
  }

  List<AdminMonitoringStation> get _rainStations {
    final now = DateTime.now().toUtc().add(const Duration(hours: 7));
    final today = DateTime(now.year, now.month, now.day);
    final stations = _stations.where((station) {
      if (!station.supportsRainfall || station.rainfall == null) return false;
      if (!_showAllRainfall) {
        final measured = station.rainfall!.measuredAt.toUtc().add(
          const Duration(hours: 7),
        );
        if (measured.isBefore(today) ||
            measured.isAfter(today.add(const Duration(days: 1)))) {
          return false;
        }
      }
      return true;
    }).toList()..sort((a, b) => b.rainfall!.value.compareTo(a.rainfall!.value));
    return stations.take(5).toList();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('home-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * 0.2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'home-web',
          onOpenContacts: () => _openDestination(context, 'Kontak Penting'),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: sidebarWidth,
                      child: _WebSidebar(
                        destinations: _navigation,
                        keyPrefix: 'home-web',
                        onSelect: (title) => _openDestination(context, title),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _searchController,
                          compact: !wide,
                          keyPrefix: 'home-web',
                          onSearch: _submitSearch,
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('home-web-scroll'),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 32 : 18,
                                    20,
                                    wide ? 32 : 18,
                                    28,
                                  ),
                                  child: _WebDashboardContent(
                                    alerts: _alerts,
                                    alertsLoading: _alertsLoading,
                                    alertError: _alertError,
                                    sitabaStations: _sitabaStations,
                                    sitabaLoading: _sitabaLoading,
                                    sitabaError: _sitabaError,
                                    onRetrySitaba: _loadSitabaStations,
                                    stationsLoading: _stationsLoading,
                                    stationError: _stationError,
                                    rainfallStations: _rainStations,
                                    showAllRainfall: _showAllRainfall,
                                    onRainfallModeChanged: (showAll) =>
                                        setState(
                                          () => _showAllRainfall = showAll,
                                        ),
                                    weather: _weather,
                                    weatherLoading: _weatherLoading,
                                    weatherError: _weatherError,
                                    onWeatherRetry: () => _loadWeather(
                                      _weatherCode ?? '13.71.01.1001',
                                    ),
                                    news: _news,
                                    newsLoading: _newsLoading,
                                    newsError: _newsError,
                                    onRetryAlerts: _loadAlerts,
                                    onRetryStations: _loadStations,
                                    onRetryNews: _loadNews,
                                    onOpen: (title) =>
                                        _openDestination(context, title),
                                    onOpenStatusStation: (id) =>
                                        _openDestination(context, 'Status Siaga', stationId: id),
                                  ),
                                ),
                                if (!wide) footer,
                              ],
                            ),
                          ),
                        ),
                        if (wide) footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final item in _navigation)
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.title),
                selected: item.title == 'Beranda',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  _openDestination(context, item.title);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _WebDashboardContent extends StatelessWidget {
  const _WebDashboardContent({
    required this.alerts,
    required this.alertsLoading,
    required this.alertError,
    required this.sitabaStations,
    required this.sitabaLoading,
    required this.sitabaError,
    required this.onRetrySitaba,
    required this.stationsLoading,
    required this.stationError,
    required this.rainfallStations,
    required this.showAllRainfall,
    required this.onRainfallModeChanged,
    required this.weather,
    required this.weatherLoading,
    required this.weatherError,
    required this.onWeatherRetry,
    required this.news,
    required this.newsLoading,
    required this.newsError,
    required this.onRetryAlerts,
    required this.onRetryStations,
    required this.onRetryNews,
    required this.onOpen,
    required this.onOpenStatusStation,
  });

  final List<AlertAnnouncement> alerts;
  final bool alertsLoading;
  final String? alertError;
  final List<SitabaStation> sitabaStations;
  final bool sitabaLoading;
  final String? sitabaError;
  final VoidCallback onRetrySitaba;
  final bool stationsLoading;
  final String? stationError;
  final List<AdminMonitoringStation> rainfallStations;
  final bool showAllRainfall;
  final ValueChanged<bool> onRainfallModeChanged;
  final WeatherForecastResponse? weather;
  final bool weatherLoading;
  final String? weatherError;
  final VoidCallback onWeatherRetry;
  final List<NewsArticle> news;
  final bool newsLoading;
  final String? newsError;
  final VoidCallback onRetryAlerts;
  final VoidCallback onRetryStations;
  final VoidCallback onRetryNews;
  final ValueChanged<String> onOpen;
  final ValueChanged<String?> onOpenStatusStation;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AlertBanner(
          alerts: alerts,
          loading: alertsLoading,
          error: alertError,
          onRetry: onRetryAlerts,
          onOpen: () => onOpen('Status Siaga'),
        ),
        const SizedBox(height: 14),
        _HomeWebStatusSummary(
          stations: sitabaStations,
          loading: sitabaLoading,
          error: sitabaError,
          onRetry: onRetrySitaba,
          onOpen: onOpenStatusStation,
        ),
        const SizedBox(height: 24),
        LayoutBuilder(
          builder: (context, constraints) {
            final twoColumns = constraints.maxWidth >= 900;
            final left = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _WeatherPanel(
                  weather: weather,
                  loading: weatherLoading,
                  error: weatherError,
                  onRetry: onWeatherRetry,
                  onOpenForecast: () => onOpen('Prakiraan Cuaca'),
                ),
                const SizedBox(height: 24),
                _RainfallPanel(
                  loading: stationsLoading,
                  error: stationError,
                  stations: rainfallStations,
                  showAll: showAllRainfall,
                  onModeChanged: onRainfallModeChanged,
                  onRetry: onRetryStations,
                  onOpenAll: () => onOpen('Curah Hujan'),
                ),
              ],
            );
            final right = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _QuickAccessPanel(onOpen: onOpen),
                const SizedBox(height: 24),
                _NewsPanel(
                  articles: news,
                  loading: newsLoading,
                  error: newsError,
                  onRetry: onRetryNews,
                  onOpenAll: () => onOpen('Berita'),
                ),
              ],
            );
            if (!twoColumns) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [left, const SizedBox(height: 24), right],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 11, child: left),
                const SizedBox(width: 28),
                Expanded(flex: 8, child: right),
              ],
            );
          },
        ),
      ],
    );
    return content;
  }
}

class _HomeWebStatusSummary extends StatelessWidget {
  const _HomeWebStatusSummary({
    required this.stations,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpen,
  });

  final List<SitabaStation> stations;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<String?> onOpen;

  int _severity(SitabaStation station) {
    final match = RegExp(r'^\s*siaga\s*([1-4])\s*$', caseSensitive: false)
        .firstMatch(station.status ?? '');
    return int.tryParse(match?.group(1) ?? '') ?? 0;
  }

  String _number(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  @override
  Widget build(BuildContext context) {
    final preferences = AppPreferencesScope.maybeOf(context)?.value;
    final monitoredIds = preferences?.monitoredStationIds ?? const <String>[];
    final preferred = stations
        .where((station) => monitoredIds.contains(station.id))
        .toList();
    final candidates = preferred.isEmpty ? stations : preferred;
    final ranked = candidates.toList()
      ..sort((a, b) => _severity(b).compareTo(_severity(a)));
    final station = ranked.firstOrNull;
    final headline = loading
        ? 'Memuat data pos SITABA…'
        : error != null
        ? 'Data status siaga gagal dimuat.'
        : station == null
        ? 'Data status siaga belum tersedia.'
        : 'POS AIR ${sitabaDisplayName(station.name)}';
    final details = station == null
        ? (error == null ? 'Nama pos, kota, dan pengukuran belum tersedia dari sumber data.' : error!)
        : 'Kota belum tersedia · Tinggi muka air ${station.waterLevel == null ? 'belum tersedia' : '${_number(station.waterLevel!)} (satuan tidak disediakan)'}';

    return Container(
      key: const Key('home-web-status-summary'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFE7F3E9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF96B99C)),
      ),
      child: Row(
        children: [
          const Icon(Icons.water, color: Color(0xFF267542), size: 38),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Status Siaga Banjir',
                  key: Key('home-web-status-title'),
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(headline, key: const Key('home-web-status-station')),
                Text(details, key: const Key('home-web-status-details')),
                if (station != null) ...[
                  Text('Status: ${station.status ?? 'belum tersedia'}'),
                  if (station.measuredAt != null)
                    Text('Pengukuran: ${_homeWebDateTime(station.measuredAt!)}'),
                  if (station.measurementStale)
                    const Text('Data pengukuran lama.'),
                ],
                if (error != null)
                  TextButton(onPressed: onRetry, child: const Text('Coba lagi')),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            key: const Key('home-web-status-open'),
            onPressed: () => onOpen(station?.id),
            child: const Text('Lihat status'),
          ),
        ],
      ),
    );
  }
}

String _homeWebDateTime(DateTime value) {
  final wib = value.toUtc().add(const Duration(hours: 7));
  final date = '${wib.day.toString().padLeft(2, '0')}/${wib.month.toString().padLeft(2, '0')}/${wib.year}';
  final time = '${wib.hour.toString().padLeft(2, '0')}:${wib.minute.toString().padLeft(2, '0')} WIB';
  return '$date $time';
}

class _WebSidebar extends StatelessWidget {
  const _WebSidebar({
    required this.destinations,
    required this.onSelect,
    this.selectedTitle = 'Beranda',
    this.keyPrefix = 'home-web',
  });
  final List<_HomeDestination> destinations;
  final ValueChanged<String> onSelect;
  final String? selectedTitle;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => Container(
    color: _HomeWebScreenState._sidebarColor,
    child: Column(
      children: [
        Container(
          key: Key('$keyPrefix-sidebar-header'),
          height: 100,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          color: AppTheme.primary,
          child: Row(
            children: [
              Image.asset(
                'assets/images/logo-transparant.png',
                key: Key('$keyPrefix-logo'),
                width: 60,
                height: 60,
                fit: BoxFit.contain,
                semanticLabel: 'Logo Sumatera Barat',
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Sistem Peringatan Dini Banjir Sumatera Barat',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 24, 12, 28),
            itemCount: destinations.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final item = destinations[index];
              final selected = item.title == selectedTitle;
              return Material(
                color: selected ? AppTheme.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(30),
                child: InkWell(
                  key: Key('$keyPrefix-nav-${item.title}'),
                  borderRadius: BorderRadius.circular(30),
                  onTap: () {
                    if (item.title != selectedTitle) onSelect(item.title);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: TextStyle(
                              color: selected ? Colors.white : Colors.black87,
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                        ),
                        Icon(
                          item.icon,
                          color: selected ? Colors.white : Colors.black87,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _WebSearchHeader extends StatelessWidget {
  const _WebSearchHeader({
    required this.controller,
    required this.compact,
    required this.onSearch,
    required this.onMenu,
    this.hintText = 'Cari menu atau informasi',
    this.keyPrefix = 'home-web',
  });
  final TextEditingController controller;
  final bool compact;
  final ValueChanged<String> onSearch;
  final VoidCallback onMenu;
  final String hintText;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(compact ? 12 : 36, 18, compact ? 12 : 36, 8),
    child: Row(
      children: [
        if (compact) ...[
          IconButton(
            key: Key('$keyPrefix-open-menu'),
            tooltip: 'Buka menu',
            onPressed: onMenu,
            icon: const Icon(Icons.menu),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Material(
            elevation: 3,
            borderRadius: BorderRadius.circular(18),
            child: TextField(
              key: Key('$keyPrefix-search'),
              controller: controller,
              textInputAction: TextInputAction.search,
              onSubmitted: onSearch,
              decoration: InputDecoration(
                hintText: hintText,
                prefixIcon: const Icon(Icons.search, size: 27),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      key: const Key('home-web-voice-search'),
                      tooltip: 'Penelusuran suara',
                      onPressed: () => ScaffoldMessenger.of(context)
                          .showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Penelusuran suara belum tersedia. Ketik kata kunci untuk mencari.',
                              ),
                            ),
                          ),
                      icon: const Icon(Icons.mic_none),
                    ),
                    IconButton(
                      key: const Key('home-web-search-submit'),
                      tooltip: 'Cari',
                      onPressed: () => onSearch(controller.text),
                      icon: const Icon(Icons.arrow_forward),
                    ),
                  ],
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 19),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFD3D3D3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: const BorderSide(color: Color(0xFFD3D3D3)),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _AlertBanner extends StatelessWidget {
  const _AlertBanner({
    required this.alerts,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpen,
  });
  final List<AlertAnnouncement> alerts;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final headline = loading
        ? 'Memuat peringatan aktif…'
        : error != null
        ? error!
        : alerts.isEmpty
        ? 'Belum ada peringatan aktif'
        : '${alerts.length} peringatan aktif';
    final subtitle = alerts.isEmpty
        ? 'Informasi resmi untuk wilayah Sumatera Barat.'
        : alerts
              .take(3)
              .map((item) => item.locationLabel ?? item.title)
              .join(' · ');
    return Container(
      key: const Key('home-web-alert-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      decoration: BoxDecoration(
        color: const Color(0xFFF7B7B3),
        border: Border.all(color: const Color(0xFFD88E89)),
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 16,
        spacing: 16,
        children: [
          SizedBox(
            width: 580,
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD52E24),
                  size: 62,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        key: const Key('home-web-alert-headline'),
                        style: const TextStyle(
                          color: Color(0xFFC92D22),
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFC92D22),
                          fontSize: 16,
                        ),
                      ),
                      if (error != null)
                        TextButton(
                          onPressed: onRetry,
                          child: const Text('Coba lagi'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          FilledButton(
            key: const Key('home-web-open-alerts'),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD52E24),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 21, vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            onPressed: onOpen,
            child: const Text('Pantau Status Siaga'),
          ),
        ],
      ),
    );
  }
}

class _WeatherPanel extends StatelessWidget {
  const _WeatherPanel({
    required this.weather,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpenForecast,
  });
  final WeatherForecastResponse? weather;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onOpenForecast;

  @override
  Widget build(BuildContext context) {
    final preference = AppPreferencesScope.maybeOf(context)?.value;
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final upcoming = weather?.slots
        .where((slot) => slot.localDateTime.isAfter(nowWib))
        .toList();
    final current = upcoming == null || upcoming.isEmpty
        ? null
        : upcoming.first;
    return Container(
      key: const Key('home-web-weather-panel'),
      decoration: BoxDecoration(
        color: _HomeWebScreenState._panelColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _HomeWebScreenState._lineColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 206),
            padding: const EdgeInsets.all(24),
            color: const Color(0xFF6BA8E8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              preference?.weatherLocationName ??
                                  weather?.location.name ??
                                  'Lokasi pilihan · Sumatera Barat',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        loading
                            ? 'Memuat prakiraan…'
                            : current?.description ??
                                  (error == null
                                      ? 'Prakiraan belum tersedia'
                                      : 'Prakiraan gagal dimuat'),
                        key: const Key('home-web-weather-description'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        _temperatureRange(current),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 19,
                        ),
                      ),
                      if (error != null)
                        TextButton(
                          onPressed: onRetry,
                          child: const Text('Coba lagi'),
                        ),
                    ],
                  ),
                ),
                if (current != null) ...[
                  const SizedBox(width: 16),
                  Image.asset(
                    weatherConditionAsset(current.condition),
                    width: 74,
                    height: 74,
                    semanticLabel: current.description,
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    const Text(
                      'Prakiraan Cuaca',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextButton.icon(
                      key: const Key('home-web-weather-more'),
                      onPressed: onOpenForecast,
                      icon: const Icon(Icons.arrow_forward, size: 17),
                      label: const Text('Lihat semua'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (loading)
                  const _InlineLoading(label: 'Memuat prakiraan cuaca…')
                else if (error != null)
                  _InlineError(message: error!, onRetry: onRetry)
                else if (weather == null || weather!.slots.isEmpty)
                  const _InlineEmpty(
                    message: 'Prakiraan belum tersedia untuk lokasi ini.',
                  )
                else
                  _ForecastDayStrip(slots: weather!.slots),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ForecastDayStrip extends StatelessWidget {
  const _ForecastDayStrip({required this.slots});
  final List<WeatherForecastSlot> slots;

  @override
  Widget build(BuildContext context) {
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final today = DateTime(nowWib.year, nowWib.month, nowWib.day);
    final days = List.generate(6, (index) => today.add(Duration(days: index)));
    return SizedBox(
      height: 146,
      child: ListView.separated(
        key: const Key('home-web-forecast-list'),
        scrollDirection: Axis.horizontal,
        itemCount: days.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final day = days[index];
          final daily = slots.where((slot) {
            return slot.localDateTime.year == day.year &&
                slot.localDateTime.month == day.month &&
                slot.localDateTime.day == day.day;
          }).toList();
          final representative = daily.isEmpty ? null : daily.first;
          final temperatures = daily
              .expand(
                (slot) => [
                  slot.temperatureMinCelsius ?? slot.temperatureCelsius,
                  slot.temperatureMaxCelsius ?? slot.temperatureCelsius,
                ],
              )
              .whereType<num>()
              .toList();
          final range = temperatures.isEmpty
              ? '—'
              : '${temperatures.reduce((a, b) => a < b ? a : b).round()}° – '
                    '${temperatures.reduce((a, b) => a > b ? a : b).round()}°C';
          return Container(
            width: 112,
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
            decoration: BoxDecoration(
              color: index == 0 ? Colors.white : const Color(0xFFE8F2FC),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFD3DCE5)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x22000000),
                  blurRadius: 3,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(_weekday(day.weekday)),
                if (representative == null)
                  const Icon(
                    Icons.cloud_outlined,
                    size: 34,
                    color: Color(0xFF9EADC0),
                  )
                else
                  Image.asset(
                    weatherConditionAsset(representative.condition),
                    width: 38,
                    height: 38,
                  ),
                Text(range, maxLines: 1, style: const TextStyle(fontSize: 13)),
                Text(
                  representative?.description ?? 'Belum tersedia',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _RainfallPanel extends StatelessWidget {
  const _RainfallPanel({
    required this.loading,
    required this.error,
    required this.stations,
    required this.showAll,
    required this.onModeChanged,
    required this.onRetry,
    required this.onOpenAll,
  });
  final bool loading;
  final String? error;
  final List<AdminMonitoringStation> stations;
  final bool showAll;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onRetry;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) => _WebPanel(
    key: const Key('home-web-rainfall-panel'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            const Text(
              'Curah Hujan',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            Wrap(
              spacing: 4,
              children: [
                ChoiceChip(
                  key: const Key('home-web-rainfall-today'),
                  label: const Text('Hari ini'),
                  selected: !showAll,
                  onSelected: (_) => onModeChanged(false),
                ),
                ChoiceChip(
                  key: const Key('home-web-rainfall-all'),
                  label: const Text('Semua pengukuran'),
                  selected: showAll,
                  onSelected: (_) => onModeChanged(true),
                ),
                TextButton.icon(
                  key: const Key('home-web-rainfall-more'),
                  onPressed: onOpenAll,
                  icon: const Icon(Icons.arrow_forward, size: 16),
                  label: const Text('Lihat semua'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (loading)
          const _InlineLoading(label: 'Memuat data pos Sumatera Barat…')
        else if (error != null)
          _InlineError(message: error!, onRetry: onRetry)
        else if (stations.isEmpty)
          const _InlineEmpty(
            message: 'Belum ada pengukuran curah hujan untuk pilihan ini.',
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = constraints.maxWidth < 620 ? 150.0 : 172.0;
              return SizedBox(
                height: 190,
                child: ListView.separated(
                  key: const Key('home-web-rainfall-list'),
                  scrollDirection: Axis.horizontal,
                  itemCount: stations.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 10),
                  itemBuilder: (context, index) => SizedBox(
                    width: itemWidth,
                    child: _RainfallStationCard(station: stations[index]),
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _RainfallStationCard extends StatelessWidget {
  const _RainfallStationCard({required this.station});
  final AdminMonitoringStation station;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFD6DFE8)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 3,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Icon(
          Icons.water_drop_outlined,
          color: Color(0xFF5EBCEB),
          size: 36,
        ),
        Text(
          station.name,
          maxLines: 2,
          textAlign: TextAlign.center,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        Text(
          station.area,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
        ),
        Text(
          '${station.rainfall!.value.toStringAsFixed(station.rainfall!.value % 1 == 0 ? 0 : 1)} mm',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        Text(
          station.rainfall!.periodStart != null &&
                  station.rainfall!.periodEnd != null
              ? 'Periode ${_homeWebDateTime(station.rainfall!.periodStart!)}–${_homeWebDateTime(station.rainfall!.periodEnd!)}'
              : 'Pengukuran ${_homeWebDateTime(station.rainfall!.measuredAt)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary),
        ),
      ],
    ),
  );
}

class _QuickAccessPanel extends StatelessWidget {
  const _QuickAccessPanel({required this.onOpen});
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final phone = ImportantContactDirectory.inGroup(
      ImportantContactGroup.emergency,
    ).firstOrNull;
    final email = ImportantContactDirectory.inGroup(ImportantContactGroup.email)
        .firstOrNull;
    final social = ImportantContactDirectory.inGroup(
      ImportantContactGroup.social,
    ).firstOrNull;
    return _WebPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              const Text(
                'Akses Cepat',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              TextButton(
                key: const Key('home-web-contacts-more'),
                onPressed: () => onOpen('Kontak Penting'),
                child: const Text('Kontak penting'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              if (phone != null)
                _QuickContact(contact: phone, icon: Icons.call_rounded),
              if (email != null)
                _QuickContact(contact: email, icon: Icons.mail_outline_rounded),
              if (social != null)
                _QuickContact(contact: social, icon: Icons.camera_alt_outlined),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuickContact extends StatelessWidget {
  const _QuickContact({required this.contact, required this.icon});
  final ImportantContact contact;
  final IconData icon;

  Future<void> _open(BuildContext context) async {
    final uri = contact.uri;
    if (uri == null) return;
    try {
      final opened = await launchUrl(
        uri,
        webOnlyWindowName: '_blank',
        mode: LaunchMode.externalApplication,
      );
      if (!opened && context.mounted) _showFallback(context, uri);
    } on Object {
      if (context.mounted) _showFallback(context, uri);
    }
  }

  void _showFallback(BuildContext context, Uri uri) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Tautan tidak dapat dibuka: ${contact.value}'),
        action: SnackBarAction(
          label: 'Salin',
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: uri.toString())),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 3,
        child: IconButton(
          key: Key('home-web-quick-${contact.id}'),
          tooltip: contact.name,
          onPressed: () => _open(context),
          icon: Icon(icon, size: 34, color: Colors.black87),
          padding: const EdgeInsets.all(18),
        ),
      ),
      const SizedBox(height: 7),
      SizedBox(
        width: 94,
        child: Text(
          contact.kind == ImportantContactKind.phone
              ? 'Telepon'
              : contact.kind == ImportantContactKind.email
              ? 'Email'
              : 'Instagram',
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
        ),
      ),
    ],
  );
}

class _NewsPanel extends StatelessWidget {
  const _NewsPanel({
    required this.articles,
    required this.loading,
    required this.error,
    required this.onRetry,
    required this.onOpenAll,
  });
  final List<NewsArticle> articles;
  final bool loading;
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onOpenAll;

  @override
  Widget build(BuildContext context) => _WebPanel(
    key: const Key('home-web-news-panel'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Text(
              'Berita terkini',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            TextButton(
              key: const Key('home-web-news-more'),
              onPressed: onOpenAll,
              child: const Text('Lihat semua →'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (loading)
          const _InlineLoading(label: 'Memuat berita…')
        else if (error != null)
          _InlineError(message: error!, onRetry: onRetry)
        else if (articles.isEmpty)
          const _InlineEmpty(message: 'Belum ada berita yang diterbitkan.')
        else
          ...articles
              .take(3)
              .map(
                (article) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _NewsItem(article: article),
                ),
              ),
      ],
    ),
  );
}

class _NewsItem extends StatelessWidget {
  const _NewsItem({required this.article});
  final NewsArticle article;

  Future<void> _open(BuildContext context) async {
    try {
      final opened = await launchUrl(
        article.articleUrl,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!opened && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Artikel tidak dapat dibuka.'),
            action: SnackBarAction(
              label: 'Salin tautan',
              onPressed: () => Clipboard.setData(
                ClipboardData(text: article.articleUrl.toString()),
              ),
            ),
          ),
        );
      }
    } on Object {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Artikel tidak dapat dibuka.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(13),
    elevation: 2,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: Key('home-web-news-${article.id}'),
      onTap: () => _open(context),
      child: SizedBox(
        height: 132,
        child: Row(
          children: [
            SizedBox(
              width: 130,
              height: double.infinity,
              child: Image.network(
                article.imageUrl.toString(),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: Color(0xFFE1EAF3),
                  child: Center(
                    child: Icon(Icons.image_not_supported_outlined, size: 30),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      article.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      article.summary,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.25),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      article.sourceName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _WebFooter extends StatelessWidget {
  const _WebFooter({required this.onOpenContacts, this.keyPrefix = 'home-web'});
  final VoidCallback onOpenContacts;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final contacts = ImportantContactDirectory.contacts;
    return Container(
      key: Key('$keyPrefix-footer'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 7),
      decoration: BoxDecoration(
        color: _HomeWebScreenState._sidebarColor,
        border: Border.all(color: _HomeWebScreenState._lineColor),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = constraints.maxWidth >= 900;
          final compact = constraints.maxWidth < 620;
          final contactColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kontak Penting',
                      key: Key('$keyPrefix-footer-title'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    key: Key('$keyPrefix-footer-contacts'),
                    onPressed: onOpenContacts,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Lihat semua'),
                  ),
                ],
              ),
              Wrap(
                spacing: 10,
                runSpacing: 3,
                children: contacts
                    .map(
                      (contact) => SizedBox(
                        width: constraints.maxWidth < 620 ? 250 : 310,
                        child: _FooterContact(
                          contact: contact,
                          keyPrefix: keyPrefix,
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          );
          final storeLinks = Wrap(
            spacing: compact ? 8 : 10,
            runSpacing: 4,
            children: [
              _StoreLinkButton(
                key: Key('$keyPrefix-google-play'),
                label: 'Google Play',
                compact: compact,
              ),
              _StoreLinkButton(
                key: Key('$keyPrefix-app-store'),
                label: 'App Store',
                compact: compact,
              ),
            ],
          );
          final appTitle = const Text(
            'Info Aplikasi',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          );
          final appDetails = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sistem Peringatan Dini Banjir Sumatera Barat',
                style: TextStyle(fontSize: compact ? 12 : 13),
              ),
              const SizedBox(height: 2),
              Text(
                'Informasi cuaca, pos, dan kesiapsiagaan dari sumber aplikasi.',
                style: TextStyle(
                  fontSize: compact ? 11 : 12,
                  color: AppTheme.textSecondary,
                ),
              ),
            ],
          );
          final appColumn = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!compact)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(child: appTitle),
                    storeLinks,
                  ],
                )
              else
                appTitle,
              SizedBox(height: compact ? 3 : 4),
              appDetails,
              if (compact) ...[const SizedBox(height: 4), storeLinks],
            ],
          );
          if (!horizontal) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [contactColumn, const SizedBox(height: 6), appColumn],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 6, child: contactColumn),
              const SizedBox(width: 28),
              Expanded(flex: 4, child: appColumn),
            ],
          );
        },
      ),
    );
  }
}

class _FooterContact extends StatelessWidget {
  const _FooterContact({required this.contact, required this.keyPrefix});
  final ImportantContact contact;
  final String keyPrefix;

  Future<void> _open(BuildContext context) async {
    final uri = contact.uri;
    if (uri == null) return;
    try {
      final opened = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      );
      if (!opened && context.mounted) _offerCopy(context);
    } on Object {
      if (context.mounted) _offerCopy(context);
    }
  }

  void _offerCopy(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Kontak tidak dapat dibuka: ${contact.value}'),
        action: SnackBarAction(
          label: 'Salin',
          onPressed: () =>
              Clipboard.setData(ClipboardData(text: contact.value)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      key: Key('$keyPrefix-footer-${contact.id}'),
      onTap: () => _open(context),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: Colors.white,
              child: Icon(
                switch (contact.kind) {
                  ImportantContactKind.phone => Icons.call_outlined,
                  ImportantContactKind.email => Icons.mail_outline,
                  ImportantContactKind.social => Icons.public,
                },
                size: 16,
                color: AppTheme.primary,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    contact.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    contact.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
            IconButton(
              key: Key('$keyPrefix-footer-copy-${contact.id}'),
              tooltip: 'Salin ${contact.value}',
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.all(4),
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: contact.value));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('${contact.value} disalin.')),
                  );
                }
              },
              icon: const Icon(Icons.copy_outlined, size: 16),
            ),
          ],
        ),
      ),
    ),
  );
}

class _StoreLinkButton extends StatelessWidget {
  const _StoreLinkButton({
    super.key,
    required this.label,
    this.compact = false,
  });
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: () => ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Tautan $label belum tersedia.'))),
    style: FilledButton.styleFrom(
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      minimumSize: Size(compact ? 0 : 138, compact ? 40 : 42),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 12),
      textStyle: TextStyle(fontSize: compact ? 12 : 14),
    ),
    child: Text(label.toUpperCase()),
  );
}

class _WebPanel extends StatelessWidget {
  const _WebPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: _HomeWebScreenState._panelColor,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: _HomeWebScreenState._lineColor),
      boxShadow: const [
        BoxShadow(
          color: Color(0x26000000),
          blurRadius: 5,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

class _InlineLoading extends StatelessWidget {
  const _InlineLoading({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 10),
        Flexible(child: Text(label)),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(message, textAlign: TextAlign.center),
      TextButton.icon(
        key: const Key('home-web-retry'),
        onPressed: onRetry,
        icon: const Icon(Icons.refresh),
        label: const Text('Coba lagi'),
      ),
    ],
  );
}

class _InlineEmpty extends StatelessWidget {
  const _InlineEmpty({required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 22),
    child: Text(
      message,
      key: const Key('home-web-empty'),
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppTheme.textSecondary),
    ),
  );
}

class _HomeDestination {
  const _HomeDestination(this.title, this.icon);
  final String title;
  final IconData icon;
}

class _GeoBounds {
  const _GeoBounds({
    required this.south,
    required this.north,
    required this.west,
    required this.east,
  });
  final double south;
  final double north;
  final double west;
  final double east;

  bool contains(double latitude, double longitude) =>
      latitude >= south &&
      latitude <= north &&
      longitude >= west &&
      longitude <= east;
}

String _temperatureRange(WeatherForecastSlot? slot) {
  if (slot == null) return '—';
  final minimum = slot.temperatureMinCelsius;
  final maximum = slot.temperatureMaxCelsius;
  if (minimum != null && maximum != null) {
    return '${minimum.round()}° – ${maximum.round()}°C';
  }
  final current = slot.temperatureCelsius;
  return current == null ? '—' : '${current.round()}°C';
}

String _weekday(int weekday) => const [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
][weekday - 1];

enum _WebStationType { awlr, arr, cctv }

/// Web-only station map. The existing mobile screen remains the Android UI.
class PetaStasiunWebScreen extends StatefulWidget {
  const PetaStasiunWebScreen({
    super.key,
    this.monitoringStationApiClient,
    this.sitabaStationApiClient,
    this.onNavigate,
  });

  final MonitoringStationApiClient? monitoringStationApiClient;
  final SitabaStationApiClient? sitabaStationApiClient;
  final ValueChanged<String>? onNavigate;

  @override
  State<PetaStasiunWebScreen> createState() => _PetaStasiunWebScreenState();
}

class _PetaStasiunWebScreenState extends State<PetaStasiunWebScreen> {
  static const _mapBlue = Color(0xFF1976D2);
  late final _monitoring =
      widget.monitoringStationApiClient ?? MonitoringStationApiClient();
  late final _sitaba =
      widget.sitabaStationApiClient ?? SitabaStationApiClient();
  final _mapController = MapController();
  final _search = TextEditingController();
  final _headerSearch = TextEditingController();
  _WebStationType _type = _WebStationType.awlr;
  SitabaStationsResponse? _sitabaResponse;
  List<AdminMonitoringStation> _monitoringStations = const [];
  String? _selectedKey;
  String? _error;
  String _query = '';
  bool _loading = true;
  bool _tileError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _headerSearch.dispose();
    _mapController.dispose();
    super.dispose();
  }

  bool _valid(double lat, double lon) =>
      lat.isFinite &&
      lon.isFinite &&
      lat >= -3.5 &&
      lat <= 0.8 &&
      lon >= 98 &&
      lon <= 102.5;

  Future<void> _load() async {
    if (_type == _WebStationType.cctv) {
      setState(() {
        _loading = false;
        _error = null;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_type == _WebStationType.awlr) {
        final response = await _sitaba.fetchStations();
        if (!mounted) return;
        setState(() {
          _sitabaResponse = response;
          _loading = false;
        });
      } else {
        final stations = await _monitoring.fetchStations();
        if (!mounted) return;
        setState(() {
          _monitoringStations = stations;
          _loading = false;
        });
      }
      _centerSelected();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error is SitabaStationApiException ||
                error is MonitoringStationApiException
            ? error.toString()
            : 'Data stasiun gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  List<SitabaStation> get _awlr =>
      (_sitabaResponse?.stations ?? const <SitabaStation>[])
          .where((s) => _valid(s.latitude, s.longitude))
          .where(
            (s) =>
                _query.isEmpty ||
                '${sitabaDisplayName(s.name)} ${s.manager}'
                    .toLowerCase()
                    .contains(_query.toLowerCase()),
          )
          .toList();
  List<AdminMonitoringStation> get _arr => _monitoringStations
      .where((s) => s.stationType == 'arr' && _valid(s.latitude, s.longitude))
      .where(
        (s) =>
            _query.isEmpty ||
            '${s.name} ${s.area} ${s.streetName ?? ''}'.toLowerCase().contains(
              _query.toLowerCase(),
            ),
      )
      .toList();

  String _sKey(SitabaStation s) => 'sitaba-${s.id}';
  String _mKey(AdminMonitoringStation s) => 'monitoring-${s.id}';
  SitabaStation? get _selectedAwlr =>
      _awlr.where((s) => _sKey(s) == _selectedKey).firstOrNull ??
      _awlr.firstOrNull;
  AdminMonitoringStation? get _selectedArr =>
      _arr.where((s) => _mKey(s) == _selectedKey).firstOrNull ??
      _arr.firstOrNull;

  void _centerSelected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final point = _type == _WebStationType.awlr
          ? (_selectedAwlr == null
                ? null
                : LatLng(_selectedAwlr!.latitude, _selectedAwlr!.longitude))
          : (_selectedArr == null
                ? null
                : LatLng(_selectedArr!.latitude, _selectedArr!.longitude));
      if (point != null) {
        try {
          _mapController.move(point, 8);
        } catch (_) {}
      }
    });
  }

  void _choose(_WebStationType type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      _selectedKey = null;
      _query = '';
      _search.clear();
    });
    _load();
  }

  void _select(String key, LatLng point) {
    setState(() => _selectedKey = key);
    _mapController.move(
      point,
      _mapController.camera.zoom < 8 ? 8 : _mapController.camera.zoom,
    );
  }

  void _openDetail() {
    if (_type == _WebStationType.awlr) {
      final station = _selectedAwlr;
      if (station == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SitabaDetailPosScreen(
            station: station,
            cacheStale: _sitabaResponse?.cacheStale ?? false,
          ),
        ),
      );
    } else if (_type == _WebStationType.arr) {
      final station = _selectedArr;
      if (station == null) return;
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => LiveDetailPosScreen(
            stationId: station.id,
            initialStation: station,
            apiClient: _monitoring,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('station-map-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'station-map-web',
          onOpenContacts: () => widget.onNavigate?.call('Kontak Penting'),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: sidebarWidth,
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Peta Stasiun',
                        keyPrefix: 'station-map-web',
                        onSelect: (title) {
                          if (title != 'Peta Stasiun') {
                            widget.onNavigate?.call(title);
                          }
                        },
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _headerSearch,
                          compact: !wide,
                          keyPrefix: 'station-map-web',
                          onSearch: (query) {
                            final value = query.trim().toLowerCase();
                            final destination = value.contains('siaga')
                                ? 'Status Siaga'
                                : value.contains('beranda')
                                ? 'Beranda'
                                : value.contains('hujan')
                                ? 'Curah Hujan'
                                : value.contains('lapor')
                                ? 'Laporan'
                                : value.contains('donasi') ||
                                      value.contains('volunteer')
                                ? 'Donasi dan Volunteer'
                                : value.contains('pengaturan')
                                ? 'Pengaturan'
                                : null;
                            if (destination == null) {
                              _search.text = query;
                              setState(() => _query = query);
                            } else {
                              widget.onNavigate?.call(destination);
                            }
                          },
                          onMenu: () => _showStationNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('station-map-web-scroll'),
                            child: Column(
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 32 : 18,
                                    20,
                                    wide ? 32 : 18,
                                    28,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Peta Stasiun',
                                        style: TextStyle(
                                          fontSize: 36,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                      LayoutBuilder(
                                        builder: (context, bodyConstraints) {
                                          final desktop =
                                              bodyConstraints.maxWidth >= 900;
                                          final map = _mapPanel(
                                            bodyConstraints.maxWidth,
                                            desktop,
                                          );
                                          final side = _sidePanel();
                                          if (!desktop) {
                                            return Column(
                                              children: [
                                                map,
                                                const SizedBox(height: 18),
                                                side,
                                              ],
                                            );
                                          }
                                          return Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(flex: 7, child: map),
                                              const SizedBox(width: 24),
                                              Expanded(flex: 4, child: side),
                                            ],
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                if (!wide) footer,
                              ],
                            ),
                          ),
                        ),
                        if (wide) footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  void _showStationNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final destination in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(destination.icon),
                title: Text(destination.title),
                selected: destination.title == 'Peta Stasiun',
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (destination.title != 'Peta Stasiun') {
                    widget.onNavigate?.call(destination.title);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _mapPanel(double width, bool desktop) {
    final height = desktop ? (width * .72).clamp(460.0, 900.0) : 430.0;
    final points =
        <
          ({
            String key,
            LatLng point,
            String name,
            bool selected,
            IconData icon,
            Color color,
          })
        >[];
    if (_type == _WebStationType.awlr) {
      for (final station in _awlr) {
        points.add((
          key: _sKey(station),
          point: LatLng(station.latitude, station.longitude),
          name: sitabaDisplayName(station.name),
          selected: _sKey(station) == _selectedKey,
          icon: Icons.water_drop,
          color: const Color(0xFF159447),
        ));
      }
    } else if (_type == _WebStationType.arr) {
      for (final station in _arr) {
        points.add((
          key: _mKey(station),
          point: LatLng(station.latitude, station.longitude),
          name: station.name,
          selected: _mKey(station) == _selectedKey,
          icon: Icons.cloud,
          color: _mapBlue,
        ));
      }
    }
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF91AFCB)),
        borderRadius: BorderRadius.circular(8),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        children: [
          FlutterMap(
            key: const Key('station-map-web-view'),
            mapController: _mapController,
            options: const MapOptions(
              initialCenter: LatLng(-0.65, 100.35),
              initialZoom: 7,
              minZoom: 5,
              maxZoom: 17,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.banjir_sumbar',
                maxNativeZoom: 19,
                errorTileCallback: (tile, error, stackTrace) {
                  if (mounted && !_tileError) setState(() => _tileError = true);
                },
              ),
              MarkerLayer(
                markers: points.map((item) {
                  return Marker(
                    point: item.point,
                    width: 48,
                    height: 54,
                    child: Semantics(
                      button: true,
                      label: item.name,
                      child: GestureDetector(
                        key: Key('station-map-web-marker-${item.key}'),
                        onTap: () => _select(item.key, item.point),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: item.selected ? 38 : 32,
                              height: item.selected ? 38 : 32,
                              decoration: BoxDecoration(
                                color: item.selected ? _mapBlue : item.color,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black38,
                                    blurRadius: 5,
                                  ),
                                ],
                              ),
                              child: Icon(
                                item.icon,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            const Icon(
                              Icons.arrow_drop_down,
                              size: 14,
                              color: _mapBlue,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const RichAttributionWidget(
                alignment: AttributionAlignment.bottomRight,
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          if (_tileError)
            const Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Material(
                color: Color(0xFFFFF3CD),
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Sebagian peta gagal dimuat.'),
                ),
              ),
            ),
          if (_loading ||
              _error != null ||
              (_type != _WebStationType.cctv && points.isEmpty))
            Positioned.fill(
              child: ColoredBox(
                color: Colors.white.withValues(alpha: .78),
                child: Center(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: _loading
                          ? const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                SizedBox(width: 12),
                                Text('Memuat data pos…'),
                              ],
                            )
                          : Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _error == null
                                      ? Icons.location_off_outlined
                                      : Icons.cloud_off_outlined,
                                  size: 36,
                                  color: AppTheme.primary,
                                ),
                                const SizedBox(height: 8),
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 300,
                                  ),
                                  child: Text(
                                    _error ??
                                        (_type == _WebStationType.cctv
                                            ? 'CCTV belum tersedia karena sumber kamera belum terhubung.'
                                            : 'Tidak ada pos ${_type.name.toUpperCase()} yang cocok.'),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                if (_error != null)
                                  TextButton(
                                    onPressed: _load,
                                    child: const Text('Coba lagi'),
                                  ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sidePanel() {
    final awlrStation = _selectedAwlr;
    final arrStation = _selectedArr;
    final stationName = switch (_type) {
      _WebStationType.awlr => awlrStation?.name,
      _WebStationType.arr => arrStation?.name,
      _WebStationType.cctv => null,
    };
    final stationArea = switch (_type) {
      _WebStationType.awlr => awlrStation?.manager,
      _WebStationType.arr => arrStation?.area,
      _WebStationType.cctv => null,
    };
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFBCD7F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF91AFCB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('station-map-web-filter-search'),
                controller: _search,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Cari pos atau wilayah',
                  isDense: true,
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
              const SizedBox(height: 8),
              for (final option
                  in <({_WebStationType type, String label, Color color})>[
                    (
                      type: _WebStationType.awlr,
                      label: 'Pos tinggi muka air (AWLR)',
                      color: Color(0xFF159447),
                    ),
                    (
                      type: _WebStationType.arr,
                      label: 'Pos curah hujan (ARR)',
                      color: _mapBlue,
                    ),
                    (
                      type: _WebStationType.cctv,
                      label: 'CCTV',
                      color: Color(0xFFD85F5F),
                    ),
                  ]) ...[
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    key: Key('station-map-web-filter-${option.type.name}'),
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: Icon(
                      _type == option.type
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: _type == option.type
                          ? option.color
                          : Colors.black54,
                    ),
                    title: Text(option.label),
                    onTap: () => _choose(option.type),
                  ),
                ),
                if (option.type != _WebStationType.cctv)
                  const Divider(height: 1),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFFBCD7F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF91AFCB)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Text(
                  stationName == null
                      ? (_type == _WebStationType.cctv
                            ? 'CCTV belum tersedia'
                            : 'Pilih marker pos')
                      : sitabaDisplayName(stationName),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (stationName != null) ...[
                const SizedBox(height: 14),
                Text(
                  stationArea ?? 'Wilayah belum tersedia',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 10),
                if (_type == _WebStationType.awlr && awlrStation != null) ...[
                  Text(
                    'AWLR • ${awlrStation.status ?? 'Status belum tersedia'}',
                  ),
                  Text(
                    awlrStation.waterLevel == null
                        ? 'Tinggi muka air belum tersedia'
                        : '${awlrStation.waterLevel} m',
                  ),
                  if (awlrStation.measuredAt != null)
                    Text('Pengukuran: ${awlrStation.measuredAt!.toLocal()}'),
                  if (awlrStation.measurementStale ||
                      (_sitabaResponse?.cacheStale ?? false))
                    const Chip(
                      avatar: Icon(Icons.schedule),
                      label: Text('Data lama'),
                    ),
                ] else if (_type == _WebStationType.arr &&
                    arrStation != null) ...[
                  const Text('ARR • Curah hujan'),
                  if (arrStation.rainfall != null) ...[
                    Text('${arrStation.rainfall!.value} mm'),
                    Text(
                      'Pengukuran: ${arrStation.rainfall!.measuredAt.toLocal()}',
                    ),
                    if (DateTime.now()
                            .difference(
                              arrStation.rainfall!.measuredAt.toLocal(),
                            )
                            .inMinutes >
                        (arrStation.measurementStaleAfterMinutes ?? 180))
                      const Chip(
                        avatar: Icon(Icons.schedule),
                        label: Text('Data lama'),
                      ),
                  ] else
                    const Text('Pengukuran belum tersedia'),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('station-map-web-detail'),
                    onPressed: _openDetail,
                    child: const Text('Lihat Detail Lokasi'),
                  ),
                ),
              ] else if (_type == _WebStationType.cctv)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    'Belum ada sumber kamera yang terhubung.',
                    textAlign: TextAlign.center,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

enum _RainfallWebPeriod { all, minimumValue }

/// Web presentation of operational rainfall measurements and their source history.
class CurahHujanWebScreen extends StatefulWidget {
  const CurahHujanWebScreen({
    super.key,
    this.monitoringStationApiClient,
    this.onNavigate,
  });

  final MonitoringStationApiClient? monitoringStationApiClient;
  final ValueChanged<String>? onNavigate;

  @override
  State<CurahHujanWebScreen> createState() => _CurahHujanWebScreenState();
}

class _CurahHujanWebScreenState extends State<CurahHujanWebScreen> {
  static const _panelColor = Color(0xFFBCD7F2);
  static const _lineColor = Color(0xFF91AFCB);
  static const _minimumRainMm = 15.0;

  late final MonitoringStationApiClient _client =
      widget.monitoringStationApiClient ?? MonitoringStationApiClient();
  final _headerSearch = TextEditingController();
  final _stationSearch = TextEditingController();
  List<AdminMonitoringStation> _stations = const [];
  String? _error;
  String _area = 'Semua kota';
  String _query = '';
  String? _selectedStationId;
  _RainfallWebPeriod _period = _RainfallWebPeriod.all;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _headerSearch.dispose();
    _stationSearch.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stations = (await _client.fetchStations())
          .where(
            (station) =>
                station.latitude >= -3.5 &&
                station.latitude <= 0.8 &&
                station.longitude >= 98.0 &&
                station.longitude <= 102.5,
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _stations = stations;
        _loading = false;
        if (!_visibleStations.any(
          (station) => station.id == _selectedStationId,
        )) {
          _selectedStationId = _visibleStations.firstOrNull?.id;
        }
      });
    } on MonitoringStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'Data curah hujan belum dapat dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  DateTime _wib(DateTime value) => value.toUtc().add(const Duration(hours: 7));

  List<String> get _areas {
    final values =
        _stations
            .where(
              (station) => station.supportsRainfall && station.rainfall != null,
            )
            .map((station) => station.area)
            .toSet()
            .toList()
          ..sort();
    return ['Semua kota', ...values];
  }

  List<AdminMonitoringStation> get _visibleStations {
    final search = _query.trim().toLowerCase();
    final rows = _stations.where((station) {
      final rainfall = station.rainfall;
      if (!station.supportsRainfall || rainfall == null) return false;
      if (_area != 'Semua kota' && station.area != _area) return false;
      if (search.isNotEmpty &&
          !'${station.name} ${station.area} ${station.streetName ?? ''}'
              .toLowerCase()
              .contains(search)) {
        return false;
      }
      if (_period == _RainfallWebPeriod.minimumValue &&
          rainfall.value < _minimumRainMm) {
        return false;
      }
      return true;
    }).toList()..sort((a, b) => b.rainfall!.value.compareTo(a.rainfall!.value));
    return rows;
  }

  AdminMonitoringStation? get _selectedStation {
    for (final station in _visibleStations) {
      if (station.id == _selectedStationId) return station;
    }
    return _visibleStations.firstOrNull;
  }

  void _updateFilters(VoidCallback update) {
    setState(() {
      update();
      if (!_visibleStations.any(
        (station) => station.id == _selectedStationId,
      )) {
        _selectedStationId = _visibleStations.firstOrNull?.id;
      }
    });
  }

  void _openDetail(AdminMonitoringStation station) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LiveDetailPosScreen(
          stationId: station.id,
          initialStation: station,
          apiClient: _client,
        ),
      ),
    );
  }

  String _timeLabel(DateTime value) {
    final local = _wib(value);
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} WIB';
  }

  String _periodLabel(StationMeasurement reading) {
    final start = reading.periodStart;
    final end = reading.periodEnd;
    if (start == null || end == null) return _dateTimeLabel(_wib(reading.measuredAt));
    final localStart = _wib(start);
    final localEnd = _wib(end);
    if (localStart.year == localEnd.year &&
        localStart.month == localEnd.month &&
        localStart.day == localEnd.day) {
      return '${_timeLabel(localStart)}–${_timeLabel(localEnd)}';
    }
    return '${_dateTimeLabel(localStart)}–${_dateTimeLabel(localEnd)} WIB';
  }

  String _dateTimeLabel(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')} ${_timeLabel(value)}';

  bool _isStale(AdminMonitoringStation station) {
    final threshold = station.measurementStaleAfterMinutes;
    if (threshold == null || station.rainfall == null) return false;
    return _wib(DateTime.now()).difference(_wib(station.rainfall!.measuredAt)) >
        Duration(minutes: threshold);
  }

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final destination in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(destination.icon),
                title: Text(destination.title),
                selected: destination.title == 'Curah Hujan',
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (destination.title != 'Curah Hujan') {
                    widget.onNavigate?.call(destination.title);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('rainfall-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'rainfall-web',
          onOpenContacts: () => widget.onNavigate?.call('Kontak Penting'),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: sidebarWidth,
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Curah Hujan',
                        keyPrefix: 'rainfall-web',
                        onSelect: (title) {
                          if (title != 'Curah Hujan') {
                            widget.onNavigate?.call(title);
                          }
                        },
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _headerSearch,
                          compact: !wide,
                          keyPrefix: 'rainfall-web',
                          onSearch: (query) {
                            setState(() {
                              _query = query;
                              _stationSearch.text = query;
                            });
                          },
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('rainfall-web-scroll'),
                            child: Column(
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 32 : 18,
                                    20,
                                    wide ? 32 : 18,
                                    28,
                                  ),
                                  child: _content(constraints.maxWidth, wide),
                                ),
                                if (!wide) footer,
                              ],
                            ),
                          ),
                        ),
                        if (wide) footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _content(double screenWidth, bool wide) {
    final rows = _visibleStations;
    final selected = _selectedStation;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Curah Hujan',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Pengukuran sensor curah hujan. Nilai dan periode mengikuti data sumber.',
          style: TextStyle(fontSize: 16, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 850;
            final search = TextField(
              key: const Key('rainfall-web-search'),
              controller: _stationSearch,
              onChanged: (value) => _updateFilters(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Cari lokasi',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _stationSearch.clear();
                          _updateFilters(() => _query = '');
                        },
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            );
            final area = DropdownButtonFormField<String>(
              key: const Key('rainfall-web-area-filter'),
              isExpanded: true,
              initialValue: _areas.contains(_area) ? _area : 'Semua kota',
              decoration: InputDecoration(
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                filled: true,
                fillColor: const Color(0xFFBCD7F2),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
              ),
              items: _areas
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(value, overflow: TextOverflow.ellipsis),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  _updateFilters(() => _area = value ?? 'Semua kota'),
            );
            final period = SegmentedButton<_RainfallWebPeriod>(
              key: const Key('rainfall-web-period-filter'),
              segments: const [
                ButtonSegment(
                  value: _RainfallWebPeriod.all,
                  label: Text('Semua pengukuran'),
                ),
                ButtonSegment(
                  value: _RainfallWebPeriod.minimumValue,
                  label: Text('≥15 mm per pengukuran'),
                ),
              ],
              selected: {_period},
              onSelectionChanged: (selection) =>
                  _updateFilters(() => _period = selection.first),
            );
            if (!horizontal) {
              return Column(
                children: [
                  search,
                  const SizedBox(height: 12),
                  area,
                  const SizedBox(height: 12),
                  period,
                ],
              );
            }
            return Row(
              children: [
                Expanded(flex: 5, child: search),
                const SizedBox(width: 18),
                Expanded(flex: 2, child: area),
                const SizedBox(width: 18),
                Expanded(flex: 3, child: period),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        if (_loading)
          const _RainfallWebStateCard(
            key: Key('rainfall-web-loading'),
            child: _InlineLoading(label: 'Memuat data sensor hujan…'),
          )
        else if (_error != null)
          _RainfallWebStateCard(
            key: const Key('rainfall-web-error'),
            child: _InlineError(message: _error!, onRetry: _load),
          )
        else if (rows.isEmpty)
          _RainfallWebStateCard(
            key: const Key('rainfall-web-empty'),
            child: _InlineEmpty(
              message:
                  _stations.any(
                    (station) =>
                        station.supportsRainfall && station.rainfall != null,
                  )
                  ? 'Tidak ada pengukuran yang sesuai dengan filter.'
                  : 'Belum ada data pengukuran curah hujan.',
            ),
          )
        else ...[
          Text(
            'Menampilkan ${rows.length} dari ${_stations.where((station) => station.supportsRainfall && station.rainfall != null).length} pos dengan pengukuran',
            key: const Key('rainfall-web-result-count'),
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 12),
          if (screenWidth >= 900)
            _desktopTable(rows, selected)
          else
            _mobileRows(rows, selected),
          const SizedBox(height: 18),
          if (selected != null) _historyPanel(selected),
          const SizedBox(height: 16),
          const Text(
            'Filter ≥15 mm per pengukuran. Periode dicantumkan bila tersedia dari sumber sensor.',
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ],
    );
  }

  Widget _desktopTable(
    List<AdminMonitoringStation> rows,
    AdminMonitoringStation? selected,
  ) => Container(
    key: const Key('rainfall-web-table'),
    width: double.infinity,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: _panelColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _lineColor),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 5,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Column(
      children: [
        Container(
          color: AppTheme.primary,
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 18, vertical: 18),
            child: Row(
              children: [
                Expanded(flex: 4, child: Text('POS', style: _tableHeading)),
                Expanded(
                  flex: 2,
                  child: Text('CURAH HUJAN', style: _tableHeading),
                ),
                Expanded(flex: 2, child: Text('KLASIFIKASI', style: _tableHeading)),
                Expanded(flex: 2, child: Text('WAKTU', style: _tableHeading)),
                SizedBox(width: 48),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        for (final station in rows) ...[
          InkWell(
            key: Key('rainfall-web-row-${station.id}'),
            onTap: () => setState(() => _selectedStationId = station.id),
            child: Container(
              color: selected?.id == station.id
                  ? const Color(0xFFDCEBFA)
                  : Colors.transparent,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          station.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(station.area),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${_formatMeasurement(station.rainfall!.value)} mm',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(_classificationLabel(station.rainfall!)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(_periodLabel(station.rainfall!)),
                  ),
                  SizedBox(
                    width: 48,
                    child: IconButton(
                      key: Key('rainfall-web-detail-${station.id}'),
                      tooltip: 'Buka detail ${station.name}',
                      onPressed: () => _openDetail(station),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (station != rows.last) const Divider(height: 1),
        ],
      ],
    ),
  );

  static const _tableHeading = TextStyle(
    color: Colors.white,
    fontSize: 18,
    fontWeight: FontWeight.w800,
  );

  Widget _mobileRows(
    List<AdminMonitoringStation> rows,
    AdminMonitoringStation? selected,
  ) => Column(
    key: const Key('rainfall-web-mobile-list'),
    children: [
      for (final station in rows)
        Card(
          key: Key('rainfall-web-row-${station.id}'),
          color: selected?.id == station.id
              ? const Color(0xFFDCEBFA)
              : _panelColor,
          child: ListTile(
            onTap: () => setState(() => _selectedStationId = station.id),
            title: Text(
              station.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${station.area}\n${_classificationLabel(station.rainfall!)} · ${_periodLabel(station.rainfall!)}',
            ),
            isThreeLine: true,
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${_formatMeasurement(station.rainfall!.value)} mm',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                IconButton(
                  key: Key('rainfall-web-detail-${station.id}'),
                  tooltip: 'Buka detail ${station.name}',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openDetail(station),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _historyPanel(AdminMonitoringStation station) {
    final history = station.rainfallHistory;
    return Container(
      key: const Key('rainfall-web-history-panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFE4F0FA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x22000000),
            blurRadius: 5,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            station.name,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const Text('Riwayat sensor 24 jam terakhir · mm per periode'),
          const SizedBox(height: 12),
          if (history.isEmpty)
            const SizedBox(
              height: 170,
              child: Center(
                child: Text('Riwayat 24 jam belum tersedia dari sumber data.'),
              ),
            )
          else
            SizedBox(
              key: const Key('rainfall-web-history-chart'),
              height: 190,
              width: double.infinity,
              child: CustomPaint(
                painter: _RainfallHistoryPainter(history),
                child: const SizedBox.expand(),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              Text('Pengukuran terbaru: ${_periodLabel(station.rainfall!)}'),
              if (station.rainfall!.sourceName case final source?)
                Text('Sumber: $source'),
              if (_isStale(station))
                const Chip(
                  avatar: Icon(Icons.schedule),
                  label: Text('Data lama'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  String _classificationLabel(StationMeasurement value) =>
      value.dataClassification ?? 'Klasifikasi belum tersedia';

  String _formatMeasurement(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
}

class _RainfallWebStateCard extends StatelessWidget {
  const _RainfallWebStateCard({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: _CurahHujanWebScreenState._panelColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: _CurahHujanWebScreenState._lineColor),
    ),
    child: child,
  );
}

class _RainfallHistoryPainter extends CustomPainter {
  const _RainfallHistoryPainter(this.history);
  final List<StationMeasurement> history;

  @override
  void paint(Canvas canvas, Size size) {
    if (history.isEmpty || size.isEmpty) return;
    const inset = 12.0;
    final chart = Rect.fromLTWH(
      inset,
      inset,
      size.width - inset * 2,
      size.height - inset * 2,
    );
    final axis = Paint()
      ..color = const Color(0xFF7890A5)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(chart.left, chart.bottom),
      Offset(chart.right, chart.bottom),
      axis,
    );
    final times = history.map((item) => item.measuredAt.millisecondsSinceEpoch);
    final minTime = times.reduce((a, b) => a < b ? a : b).toDouble();
    final maxTime = times.reduce((a, b) => a > b ? a : b).toDouble();
    final maxValue = history
        .map((item) => item.value)
        .reduce((a, b) => a > b ? a : b);
    final points = history.map((item) {
      final x = maxTime == minTime
          ? chart.center.dx
          : chart.left +
                (item.measuredAt.millisecondsSinceEpoch - minTime) /
                    (maxTime - minTime) *
                    chart.width;
      final y = maxValue <= 0
          ? chart.bottom
          : chart.bottom - item.value / maxValue * (chart.height - 8);
      return Offset(x, y);
    }).toList();
    final line = Paint()
      ..color = const Color(0xFF202A32)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;
    final path = ui.Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, line);
    final marker = Paint()..color = AppTheme.primary;
    for (final point in points) {
      canvas.drawCircle(point, 4, marker);
    }
  }

  @override
  bool shouldRepaint(covariant _RainfallHistoryPainter oldDelegate) =>
      oldDelegate.history != history;
}
