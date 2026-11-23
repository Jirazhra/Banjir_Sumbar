import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'dart:ui' as ui;
import 'dart:async';

import 'package:latlong2/latlong.dart';

import '../models/ai_river_watch_reading.dart';
import '../models/important_contact.dart';
import '../models/weather_forecast.dart';
import '../models/news_article.dart';
import '../models/evacuation_location.dart';
import '../services/news_api_client.dart';
import '../services/alert_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/evacuation_location_api_client.dart';
import '../widgets/news_article_card.dart';
import '../theme/app_theme.dart';
import '../services/settings_navigation.dart';
import '../services/app_preferences_repository.dart';
import '../services/weather_api_client.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import '../widgets/important_contact_tile.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';
import 'prakiraan_cuaca_screen.dart';
import 'peta_stasiun_screen.dart';
import 'status_siaga_screen.dart';
import 'titik_evakuasi_screen.dart';
import '../models/sitaba_station.dart';
import '../services/sitaba_station_api_client.dart';
import '../utils/sitaba_demo_data.dart';
import '../utils/sitaba_station_presentation.dart';
import 'sitaba_detail_pos_screen.dart';
import 'news_list_screen.dart';
import '../services/ai_river_watch_api_client.dart';
import 'ai_river_watch_screen.dart';

class HomePlaceholderScreen extends StatelessWidget {
  const HomePlaceholderScreen({
    super.key,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
  });
  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;

  void _openRainfall(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()));
  void _openForecast(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => const PrakiraanCuacaScreen()));
  void _openWarningStatus(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const StatusSiagaScreen()));
  void _openEvacuation(
    BuildContext context, {
    EvacuationLocationApiClient? apiClient,
    EvacuationOriginProvider? originProvider,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => TitikEvakuasiScreen(
        apiClient: apiClient,
        originProvider:
            originProvider ?? const DeviceEvacuationOriginProvider(),
      ),
    ),
  );
  void _openStationMap(BuildContext context, {bool openCctv = false}) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PetaStasiunScreen(openCctv: openCctv),
        ),
      );
  void _openDonation(BuildContext context) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => const DonationScreen()));
  void _openReports(BuildContext context) =>
      Navigator.of(context).pushNamed('/reports');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('home-alerts'),
        tooltip: 'Status Siaga Pos',
        icon: const Icon(Icons.warning_amber_rounded),
        onPressed: () => _openWarningStatus(context),
      ),
      title: const Text('Beranda'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('home-settings'),
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings),
          onPressed: () => SettingsNavigation.open(
            context,
            monitoringStationApiClient: monitoringStationApiClient,
          ),
        ),
      ],
    ),
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF4F9FF), Color(0xFFEAF5FF), Color(0xFFF8FBFF)],
        ),
      ),
      child: CustomPaint(
        painter: _SoftSkyWavePainter(),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: ListView(
              key: const Key('home-page-scroll'),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              children: [
                _WeatherCard(
                  apiClient: weatherApiClient,
                  onMap: () => _openStationMap(context),
                  onCctv: () => _openStationMap(context, openCctv: true),
                  onEmergency: () => _showEmergencyContacts(context),
                ),
                const SizedBox(height: 16),
                const _AiRiverWatchHomeCard(),
                const SizedBox(height: 16),
                const _StatusCard(),
                const SizedBox(height: 14),
                _EvacuationSummary(
                  apiClient: evacuationLocationApiClient,
                  originProvider: evacuationOriginProvider,
                  onOpenList: () => _openEvacuation(
                    context,
                    apiClient: evacuationLocationApiClient,
                    originProvider: evacuationOriginProvider,
                  ),
                  onOpenLocation: (id) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TitikEvakuasiScreen(
                        initialLocationId: id,
                        apiClient: evacuationLocationApiClient,
                        originProvider:
                            evacuationOriginProvider ??
                            const DeviceEvacuationOriginProvider(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _SectionHeading(
                  title: 'Prakiraan Cuaca',
                  icon: Icons.cloud_outlined,
                  onSeeAll: () => _openForecast(context),
                  seeAllKey: const Key('open-weather-forecast'),
                ),
                const SizedBox(height: 10),
                _ForecastStrip(
                  onTap: () => _openForecast(context),
                  apiClient: weatherApiClient,
                ),
                const SizedBox(height: 24),
                _SectionHeading(
                  title: 'Berita terkini',
                  icon: Icons.newspaper_outlined,
                  seeAllLabel: 'Lihat Berita Lainnya',
                  seeAllKey: const Key('home-news-see-all'),
                  onSeeAll: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => NewsListScreen(
                        apiClient: newsApiClient ?? NewsApiClient(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _NewsStrip(apiClient: newsApiClient ?? NewsApiClient()),
                const SizedBox(height: 18),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: AppBottomNavigationBar(
      key: const Key('home-navigation'),
      currentIndex: 0,
      onTap: (index) {
        if (index == 1) _openRainfall(context);
        if (index == 2) _openDonation(context);
        if (index == 3) _openReports(context);
      },
    ),
  );

  void _showEmergencyContacts(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => const _EmergencyContactsDialog(),
    );
  }
}

class _WeatherCard extends StatefulWidget {
  const _WeatherCard({
    required this.onMap,
    required this.onCctv,
    required this.onEmergency,
    this.apiClient,
  });
  final VoidCallback onMap;
  final VoidCallback onCctv;
  final VoidCallback onEmergency;
  final WeatherApiClient? apiClient;
  @override
  State<_WeatherCard> createState() => _WeatherCardState();
}

class _WeatherCardState extends State<_WeatherCard>
    with SingleTickerProviderStateMixin {
  late final WeatherApiClient _api = widget.apiClient ?? WeatherApiClient();
  late final AnimationController _cloudMotion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  );
  bool _cloudMotionStarted = false;
  WeatherForecastResponse? _weather;
  String? _error;
  String? _loadedCode;

  @override
  void initState() {
    super.initState();
    _cloudMotion.addStatusListener(_handleCloudMotionStatus);
  }

  void _handleCloudMotionStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed &&
        mounted &&
        !MediaQuery.disableAnimationsOf(context)) {
      _cloudMotion.reverse();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _cloudMotion
        ..stop()
        ..value = 0;
    } else if (!_cloudMotionStarted) {
      _cloudMotionStarted = true;
      _cloudMotion.forward(from: 0);
    }
    final code =
        AppPreferencesScope.maybeOf(context)?.value.weatherLocationCode ??
        '13.71.01.1001';
    if (_loadedCode != code) {
      _loadedCode = code;
      _load(code);
    }
  }

  @override
  void dispose() {
    _cloudMotion.removeStatusListener(_handleCloudMotionStatus);
    _cloudMotion.dispose();
    super.dispose();
  }

  Future<void> _load(String code) async {
    try {
      final result = await _api.fetchForecast(code);
      if (mounted && _loadedCode == code) {
        setState(() {
          _weather = result;
          _error = null;
        });
      }
    } on Object catch (error) {
      if (mounted && _loadedCode == code) {
        setState(() {
          _weather = null;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final preference = AppPreferencesScope.maybeOf(context)?.value;
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));
    final slot = _weather?.slots
        .where((item) => item.localDateTime.isAfter(nowWib))
        .firstOrNull;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF159BEA), Color(0xFF0870CC), Color(0xFF0755A8)],
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33215C91),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: Colors.white,
                size: 28,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  preference?.weatherLocationName ?? 'Belakang Pondok, Padang Selatan, Kota Padang, Sumatera Barat',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
              // Keep the icon beside the forecast only when the remaining
              // text width can accommodate scaled text. On phones, the icon
              // gets its own row so it cannot squeeze the temperature or
              // source into a few pixels.
              final narrow = constraints.maxWidth < 430 * textScale;
              final temperature = Text(
                slot == null
                    ? '--\u00B0C'
                    : slot.temperatureMinCelsius != null &&
                          slot.temperatureMaxCelsius != null
                    ? '${slot.temperatureMinCelsius!.round()}\u00B0–${slot.temperatureMaxCelsius!.round()}\u00B0C'
                    : slot.temperatureCelsius == null
                    ? '--\u00B0C'
                    : '${slot.temperatureCelsius}\u00B0C',
                key: const Key('home-current-temperature'),
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 36,
                  height: 1.05,
                  fontWeight: FontWeight.w700,
                ),
              );
              final condition = Text(
                slot?.description ?? (_error ?? 'Prakiraan sedang dimuat'),
                key: const Key('home-current-condition'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  height: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              );
              final metadata = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (_error != null)
                    TextButton(
                      onPressed: () => _load(_loadedCode ?? '13.71.01.1001'),
                      child: const Text('Coba lagi'),
                    ),
                  if (slot != null)
                    Text(
                      'Berlaku ${slot.localDateTime.hour.toString().padLeft(2, '0')}:${slot.localDateTime.minute.toString().padLeft(2, '0')} WIB',
                      key: const Key('home-current-valid-time'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.25,
                      ),
                    ),
                  if (slot != null)
                    Text(
                      'Sumber: ${slot.source}',
                      key: const Key('home-current-source'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.25,
                      ),
                    ),
                  if (_weather?.stale == true)
                    Text(
                      'Data tersimpan \u00B7 diperbarui ${_homeWibClock(_weather!.fetchedAt)} WIB',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.25,
                      ),
                    ),
                ],
              );
              final icon = slot == null
                  ? const SizedBox.shrink()
                  : AnimatedBuilder(
                      animation: _cloudMotion,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, -2 * _cloudMotion.value),
                        child: child,
                      ),
                      child: Image.asset(
                        weatherForecastAsset(slot),
                        width: narrow ? 138 : 164,
                        height: narrow ? 138 : 164,
                        fit: BoxFit.contain,
                        key: const Key('home-current-weather-icon'),
                        semanticLabel: weatherConditionIconLabel(
                          slot.condition,
                        ),
                      ),
                    );
              if (narrow) {
                // Compact, balanced layout: text on the left, illustration on
                // the right. Never let the image consume the text's width.
                final iconSize = (constraints.maxWidth * 0.40)
                    .clamp(100.0, 138.0);
                return Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            temperature,
                            const SizedBox(height: 6),
                            condition,
                            const SizedBox(height: 6),
                            metadata,
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: iconSize,
                        height: iconSize,
                        child: Center(child: icon),
                      ),
                    ],
                  ),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        temperature,
                        const SizedBox(height: 4),
                        condition,
                        metadata,
                      ],
                    ),
                  ),
                  icon,
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final map = _WeatherAction(
                icon: Icons.map_outlined,
                label: 'Peta',
                onTap: widget.onMap,
              );
              final cctv = _WeatherAction(
                icon: Icons.videocam_outlined,
                label: 'CCTV',
                onTap: widget.onCctv,
              );
              final emergency = _WeatherAction(
                icon: Icons.call_outlined,
                label: 'Darurat',
                onTap: widget.onEmergency,
              );
              final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
              if (constraints.maxWidth < 290 * textScale) {
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: map),
                        const SizedBox(width: 8),
                        Expanded(child: cctv),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(width: double.infinity, child: emergency),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: map),
                  const SizedBox(width: 8),
                  Expanded(child: cctv),
                  const SizedBox(width: 8),
                  Expanded(child: emergency),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _WeatherAction extends StatelessWidget {
  const _WeatherAction({required this.icon, required this.label, this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed:
        onTap ??
        () => ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label belum tersedia pada tahap ini.')),
        ),
    style: OutlinedButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: AppTheme.primary,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
      side: BorderSide.none,
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
    icon: Icon(icon, size: 18),
    label: Text(label, overflow: TextOverflow.ellipsis),
  );
}



class _AiRiverWatchHomeCard extends StatefulWidget {
  const _AiRiverWatchHomeCard();

  @override
  State<_AiRiverWatchHomeCard> createState() => _AiRiverWatchHomeCardState();
}

class _AiRiverWatchHomeCardState extends State<_AiRiverWatchHomeCard> {
  final AiRiverWatchApiClient _api = AiRiverWatchApiClient();
  AiRiverWatchSnapshot? _snapshot;
  bool _loading = true;
  bool _requesting = false;
  Timer? _timer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_requesting) return;
    _requesting = true;
    try {
      final result = await _api.fetchSnapshot(limit: 5);
      if (!mounted) return;
      setState(() {
        _snapshot = result;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    } finally {
      _requesting = false;
    }
  }

  void _open() => Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const AiRiverWatchScreen()),
      );

  @override
  Widget build(BuildContext context) {
    final latest = _snapshot?.latest;
    final fresh = _snapshot?.fresh == true;

    final statusLabel = _error != null
        ? 'Koneksi terputus'
        : latest == null
            ? 'Menunggu data'
            : fresh
                ? 'Data terbaru'
                : 'Data tidak diperbarui';

    final statusColor = _error != null
        ? const Color(0xFFFDE2E0)
        : fresh
            ? const Color(0xFFDDF5E7)
            : const Color(0xFFFFEED8);

    final statusTextColor = _error != null
        ? const Color(0xFFB42318)
        : fresh
            ? const Color(0xFF187342)
            : const Color(0xFF8A5A12);

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        key: const Key('open-ai-river-watch'),
        onTap: _open,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFE9F7FF), Color(0xFFF7FBFF)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFFD5EEFF),
                    child: Icon(Icons.water_drop, color: Color(0xFF0876C9)),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('AI River Watch', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF164B75))),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: statusTextColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                latest == null ? (_loading ? 'Memuat pembacaan…' : '-- cm') : '${latest.heightCm.toStringAsFixed(1)} cm',
                style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w900, color: Color(0xFF0876C9)),
              ),
              const SizedBox(height: 2),
              const Text('Tinggi air terakhir dari webcam', style: TextStyle(fontSize: 12, color: Color(0xFF526B7D))),
              const SizedBox(height: 12),
              Row(
                children: const [
                  Icon(Icons.show_chart, size: 18, color: Color(0xFF0876C9)),
                  SizedBox(width: 6),
                  Expanded(child: Text('Lihat grafik dan riwayat pemantauan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF164B75)))),
                  Icon(Icons.chevron_right, color: Color(0xFF0876C9)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatefulWidget {
  const _StatusCard();

  @override
  State<_StatusCard> createState() => _StatusCardState();
}

class _StatusCardState extends State<_StatusCard> {
  final SitabaStationApiClient _api = SitabaStationApiClient();
  SitabaStationsResponse? _response;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.fetchStations();
      if (!mounted) return;
      setState(() {
        _response = response;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error =
            'Data pos SITABA belum berhasil dimuat. Ketuk untuk mencoba lagi.';
      });
    }
  }

  SitabaStation? get _selectedStation {
    final stations = _response?.stations ?? const <SitabaStation>[];
    if (stations.isEmpty) return null;
    // Lokasi awal untuk demo; bukan hasil deteksi GPS pengguna.
    for (final station in stations) {
      if (station.name.toLowerCase().contains('kuranji')) return station;
    }
    return stations.first;
  }

  void _openDetail(SitabaStation station) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SitabaDetailPosScreen(
          station: station,
          cacheStale: _response?.cacheStale ?? false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final station = _selectedStation;
    final demo = station == null ? null : sitabaDemoFor(station);
    final subtitle = _loading
        ? 'Memuat pos pemantauan…'
        : _error != null
        ? _error!
        : station == null
        ? 'Belum ada pos SITABA tersedia. Ketuk untuk memuat ulang.'
        : '${sitabaDisplayName(station.name)} · ${demo?.area ?? station.manager}'
              '${demo == null ? '' : ' · ${demo.cm} cm (${demo.trend}, simulasi)'}';

    return Card(
      elevation: 2,
      color: const Color(0xFFFFF1EF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFFFFC7C0)),
      ),
      child: ListTile(
        key: const Key('open-warning-status'),
        onTap: station != null
            ? () => _openDetail(station)
            : _loading
            ? null
            : _load,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFFD9D6),
          child: Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFD93427),
            size: 30,
          ),
        ),
        title: Row(
          children: [
            const Expanded(
              child: Text(
                'Status Siaga Banjir',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Color(0xFF9E2019),
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
            if (demo != null) ...[
              const SizedBox(width: 6),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: Color(0xFFFFD9D2),
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(
                    'Data Demo',
                    style: TextStyle(
                      color: Color(0xFF8C231B),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF79251F),
            fontSize: 14,
            height: 1.3,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF9E2019)),
      ),
    );
  }
}

class _EvacuationSummary extends StatefulWidget {
  const _EvacuationSummary({
    required this.onOpenList,
    required this.onOpenLocation,
    this.apiClient,
    this.originProvider,
  });
  final VoidCallback onOpenList;
  final ValueChanged<String> onOpenLocation;
  final EvacuationLocationApiClient? apiClient;
  final EvacuationOriginProvider? originProvider;

  @override
  State<_EvacuationSummary> createState() => _EvacuationSummaryState();
}

class _EvacuationSummaryState extends State<_EvacuationSummary> {
  late final EvacuationLocationApiClient _api =
      widget.apiClient ?? EvacuationLocationApiClient();
  List<EvacuationLocation> _locations = const [];
  LatLng? _origin;
  bool _loading = true;
  String? _error;
  String? _locationPreferenceKey;
  int _loadGeneration = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final automaticLocation =
        AppPreferencesScope.maybeOf(context)?.value.automaticLocation ?? false;
    final key = automaticLocation.toString();
    if (_locationPreferenceKey != key) {
      _locationPreferenceKey = key;
      _load();
    }
  }

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final automaticLocation =
        AppPreferencesScope.maybeOf(context)?.value.automaticLocation ?? false;
    setState(() {
      _loading = true;
      _error = null;
      _locations = const [];
      _origin = null;
    });
    try {
      final locations = await _api.fetchLocations();
      if (!mounted || generation != _loadGeneration) return;
      LatLng? origin;
      String? locationError;
      if (automaticLocation) {
        try {
          origin =
              await (widget.originProvider ??
                      const DeviceEvacuationOriginProvider())
                  .currentPosition();
        } on Object {
          locationError =
              'Aktifkan izin lokasi di Pengaturan untuk melihat jarak.';
        }
      }
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _locations = locations
            .where(
              (item) =>
                  item.isActive &&
                  item.category == EvacuationCategory.evacuationPoint,
            )
            .toList();
        _origin = origin;
        _error = locationError;
        _loading = false;
      });
    } on Object catch (error) {
      if (mounted && generation == _loadGeneration) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  EvacuationLocation? get _nearest {
    if (_locations.isEmpty || _origin == null) return null;
    final rows = [..._locations];
    const distance = Distance();
    rows.sort(
      (a, b) => distance
          .as(LengthUnit.Meter, _origin!, a.point)
          .compareTo(distance.as(LengthUnit.Meter, _origin!, b.point)),
    );
    return rows.first;
  }

  @override
  Widget build(BuildContext context) {
    final nearest = _nearest;
    final subtitle = _loading
        ? 'Memuat lokasi evakuasi…'
        : _error != null
        ? _error!
        : nearest == null
        ? _locations.isNotEmpty && _origin == null
              ? 'Pilih/aktifkan lokasi untuk melihat titik terdekat'
              : 'Belum ada titik evakuasi tersedia'
        : '${nearest.area} • ${nearest.name}${_origin == null ? ' · Pilih/aktifkan lokasi untuk melihat jarak' : ' · ${_distanceLabel(Distance().as(LengthUnit.Meter, _origin!, nearest.point))}'}';
    return Card(
      elevation: 2,
      color: const Color(0xFFE4FAF8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFFA7E8E3)),
      ),
      child: ListTile(
        key: const Key('open-evacuation'),
        onTap: nearest != null
            ? () => widget.onOpenLocation(nearest.id)
            : _error != null
            ? _load
            : widget.onOpenList,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 12,
        ),
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFC7F5F0),
          child: Icon(
            Icons.home_work_outlined,
            color: Color(0xFF008F93),
            size: 30,
          ),
        ),
        title: const Text(
          'Titik Evakuasi',
          style: TextStyle(
            color: Color(0xFF06385A),
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, height: 1.3),
        ),
        trailing: const Icon(Icons.chevron_right, color: Color(0xFF06385A)),
      ),
    );
  }
}

String _distanceLabel(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.onSeeAll,
    this.icon,
    this.seeAllKey,
    this.seeAllLabel = 'Lihat semua',
  });
  final String title;
  final VoidCallback onSeeAll;
  final IconData? icon;
  final Key? seeAllKey;
  final String seeAllLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, color: AppTheme.primary, size: 25),
        const SizedBox(width: 8),
      ],
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Color(0xFF123B61),
            fontSize: 21,
            height: 1.2,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      Flexible(
        child: TextButton(
          key: seeAllKey,
          onPressed: onSeeAll,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  seeAllLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    color: Color(0xFF006FC9),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFF006FC9)),
            ],
          ),
        ),
      ),
    ],
  );
}

String _homeWibClock(DateTime value) {
  final wib = value.toUtc().add(const Duration(hours: 7));
  return '${wib.hour.toString().padLeft(2, '0')}:${wib.minute.toString().padLeft(2, '0')}';
}

class _SoftSkyWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final firstPaint = Paint()..color = const Color(0x182B91D0);
    final firstWave = ui.Path()
      ..moveTo(0, size.height * .86)
      ..cubicTo(
        size.width * .22,
        size.height * .80,
        size.width * .29,
        size.height * .94,
        size.width * .52,
        size.height * .88,
      )
      ..cubicTo(
        size.width * .74,
        size.height * .82,
        size.width * .83,
        size.height * .94,
        size.width,
        size.height * .85,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(firstWave, firstPaint);

    final secondPaint = Paint()..color = const Color(0x102B91D0);
    final secondWave = ui.Path()
      ..moveTo(0, size.height * .92)
      ..cubicTo(
        size.width * .25,
        size.height * .87,
        size.width * .39,
        size.height * .98,
        size.width * .63,
        size.height * .91,
      )
      ..cubicTo(
        size.width * .80,
        size.height * .86,
        size.width * .89,
        size.height * .97,
        size.width,
        size.height * .91,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(secondWave, secondPaint);
  }

  @override
  bool shouldRepaint(covariant _SoftSkyWavePainter oldDelegate) => false;
}

class _ForecastStrip extends StatefulWidget {
  const _ForecastStrip({required this.onTap, this.apiClient});
  final VoidCallback onTap;
  final WeatherApiClient? apiClient;
  @override
  State<_ForecastStrip> createState() => _ForecastStripState();
}

class _ForecastStripState extends State<_ForecastStrip> {
  late final WeatherApiClient _api = widget.apiClient ?? WeatherApiClient();
  WeatherForecastResponse? _weather;
  String? _error;
  String? _loadedCode;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code =
        AppPreferencesScope.maybeOf(context)?.value.weatherLocationCode ??
        '13.71.01.1001';
    if (_loadedCode != code) {
      _loadedCode = code;
      _load(code);
    }
  }

  Future<void> _load(String code) async {
    try {
      final result = await _api.fetchForecast(code);
      if (mounted && _loadedCode == code) {
        setState(() {
          _weather = result;
          _error = null;
        });
      }
    } on Object catch (error) {
      if (mounted && _loadedCode == code) {
        setState(() {
          _error = error.toString();
          _weather = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final stripHeight = (184 * textScale).clamp(184.0, 300.0);
    final weather = _weather;
    if (weather == null) {
      return SizedBox(
        key: const Key('home-forecast-strip'),
        height: (180 * textScale).clamp(180.0, 300.0),
        child: Center(
          child: _error == null
              ? const Text('Memuat prakiraan BMKG…')
              : TextButton(
                  onPressed: () => _load(_loadedCode ?? '13.71.01.1001'),
                  child: const Text('Prakiraan gagal dimuat · coba lagi'),
                ),
        ),
      );
    }
    final nowWib = DateTime.now().toUtc().add(const Duration(hours: 7));

    final today = DateTime(nowWib.year, nowWib.month, nowWib.day);

    final days = List<DateTime>.generate(
      6,
      (index) => today.add(Duration(days: index)),
    );

    return SizedBox(
      key: const Key('home-forecast-strip'),
      height: stripHeight,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final baseCardWidth = ((constraints.maxWidth - 20) / 3).clamp(
            104.0,
            240.0,
          );
          final cardWidth = (baseCardWidth * textScale).clamp(104.0, 280.0);
          return ScrollConfiguration(
            behavior: const MaterialScrollBehavior().copyWith(
              dragDevices: {
                PointerDeviceKind.touch,
                PointerDeviceKind.mouse,
                PointerDeviceKind.trackpad,
              },
            ),
            child: ListView(
              key: const Key('home-forecast-list'),
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < days.length; i++)
                  _buildDayCard(days[i], i, widget.onTap, cardWidth),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildDayCard(
    DateTime day,
    int index,
    VoidCallback onTap,
    double cardWidth,
  ) {
    final slots = _weather!.slots
        .where(
          (slot) =>
              slot.localDateTime.year == day.year &&
              slot.localDateTime.month == day.month &&
              slot.localDateTime.day == day.day,
        )
        .toList();
    if (slots.isEmpty) {
      return Container(
        width: cardWidth,
        margin: const EdgeInsets.only(right: 10, bottom: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFE9F4FF),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFFD5E9FC)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Text(
              _forecastWeekday(day.weekday),
              style: const TextStyle(
                color: Color(0xFF123B61),
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Icon(
              Icons.cloud_outlined,
              size: 46,
              color: Color(0xFF7892AA),
            ),
            const Text(
              'Belum tersedia',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF35536F)),
            ),
            const Text(
              'Sumber belum tersedia',
              style: TextStyle(fontSize: 13, color: Color(0xFF35536F)),
            ),
          ],
        ),
      );
    }
    final representative = slots.reduce(
      (a, b) =>
          (a.localDateTime.hour - 12).abs() <= (b.localDateTime.hour - 12).abs()
          ? a
          : b,
    );
    final temps = slots
        .expand(
          (slot) => [
            slot.temperatureMinCelsius ?? slot.temperatureCelsius,
            slot.temperatureMaxCelsius ?? slot.temperatureCelsius,
          ],
        )
        .whereType<num>()
        .toList();
    final source = representative.source;
    final dateLabel = _forecastWeekday(day.weekday);
    final range = temps.isEmpty
        ? '--\u00B0C'
        : '${temps.reduce((a, b) => a < b ? a : b).round()}\u00B0'
              ' - ${temps.reduce((a, b) => a > b ? a : b).round()}\u00B0C';
    final featured = index == 0;
    return Container(
      width: cardWidth,
      margin: const EdgeInsets.only(right: 10, bottom: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: featured
              ? const [Color(0xFF35A9F0), Color(0xFF0872CF)]
              : const [Color(0xFFE6F3FF), Color(0xFFC9E4FC)],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: featured ? const Color(0xFF77C6FA) : const Color(0xFFB7D9F6),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1F1769AA),
            blurRadius: 9,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('home-forecast-card-$index'),
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Text(
                  dateLabel,
                  style: TextStyle(
                    color: featured ? Colors.white : const Color(0xFF123B61),
                    fontSize: cardWidth < 110 ? 14 : 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Image.asset(
                  weatherForecastAsset(representative),
                  width: 64,
                  height: 64,
                  fit: BoxFit.contain,
                  key: Key('home-forecast-weather-icon-$index'),
                  semanticLabel: weatherConditionIconLabel(
                    representative.condition,
                  ),
                ),
                Text(
                  range,
                  maxLines: 1,
                  style: TextStyle(
                    color: featured ? Colors.white : const Color(0xFF123B61),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  source,
                  maxLines: 1,
                  style: TextStyle(
                    color: featured ? Colors.white : const Color(0xFF123B61),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _forecastWeekday(int weekday) => const [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
][weekday - 1];

class _NewsStrip extends StatefulWidget {
  const _NewsStrip({required this.apiClient});
  final NewsApiClient apiClient;
  @override
  State<_NewsStrip> createState() => _NewsStripState();
}

class _NewsStripState extends State<_NewsStrip> {
  List<NewsArticle> _items = const [];
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.apiClient.fetchPublished();
      if (mounted) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } on NewsApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Berita gagal dimuat. Coba lagi.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final cardHeight = (190 * scale).clamp(190.0, 320.0);
    return SizedBox(
      key: const Key('home-news-strip'),
      height: cardHeight + 18,
      child: _loading
          ? const Center(
              child: CircularProgressIndicator(key: Key('home-news-loading')),
            )
          : _error != null
          ? Center(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _error!,
                        key: const Key('home-news-error'),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        key: const Key('home-news-retry'),
                        onPressed: _load,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          : _items.isEmpty
          ? const Center(
              child: Text(
                'Belum ada berita yang diterbitkan.',
                key: Key('home-news-empty'),
              ),
            )
          : ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (var i = 0; i < _items.length; i++)
                  NewsArticleCard(
                    news: _items[i],
                    index: i,
                    width: (MediaQuery.sizeOf(context).width - 32).clamp(
                      280.0,
                      520.0,
                    ),
                    featured: true,
                    featuredHeight: cardHeight,
                  ),
              ],
            ),
    );
  }
}

class _EmergencyContactsDialog extends StatelessWidget {
  const _EmergencyContactsDialog();

  @override
  Widget build(BuildContext context) {
    final phone = ImportantContactDirectory.inGroup(
      ImportantContactGroup.emergency,
    ).where((contact) => contact.kind == ImportantContactKind.phone).toList();
    final email = ImportantContactDirectory.inGroup(ImportantContactGroup.email)
        .where((contact) => contact.kind == ImportantContactKind.email)
        .toList();
    final social =
        ImportantContactDirectory.inGroup(ImportantContactGroup.social)
            .where(
              (contact) =>
                  contact.kind == ImportantContactKind.social &&
                      contact.uri?.host.toLowerCase() == 'instagram.com' ||
                  contact.uri?.host.toLowerCase().endsWith('.instagram.com') ==
                      true,
            )
            .toList();
    return AlertDialog(
      key: const Key('emergency-contacts-dialog'),
      titlePadding: const EdgeInsets.fromLTRB(22, 18, 12, 8),
      contentPadding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
      title: Row(
        children: [
          const Expanded(child: Text('Kontak Darurat')),
          IconButton(
            key: const Key('emergency-contacts-close-icon'),
            tooltip: 'Tutup',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _EmergencyContactAction(
              id: 'emergency-contact-phone',
              label: 'Telepon',
              icon: Icons.call_outlined,
              contacts: phone,
            ),
            _EmergencyContactAction(
              id: 'emergency-contact-email',
              label: 'Email',
              icon: Icons.email_outlined,
              contacts: email,
            ),
            _EmergencyContactAction(
              id: 'emergency-contact-instagram',
              label: 'Instagram',
              icon: Icons.camera_alt_outlined,
              contacts: social,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('emergency-contacts-close'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}

class _EmergencyContactAction extends StatelessWidget {
  const _EmergencyContactAction({
    required this.id,
    required this.label,
    required this.icon,
    required this.contacts,
  });
  final String id;
  final String label;
  final IconData icon;
  final List<ImportantContact> contacts;

  @override
  Widget build(BuildContext context) {
    final available = contacts.where((contact) => contact.isUsable).toList();
    return Column(
      children: [
        for (final contact in available)
          ImportantContactTile(contact: contact, compact: true, keyPrefix: id),
        if (available.isEmpty)
          ListTile(
            key: Key(id),
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: CircleAvatar(
              backgroundColor: const Color(0xFFF0F1F3),
              child: Icon(icon, color: AppTheme.textSecondary),
            ),
            title: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text('Kontak belum tersedia'),
            trailing: const Icon(
              Icons.remove_circle_outline,
              color: AppTheme.textSecondary,
            ),
            onTap: null,
          ),
      ],
    );
  }
}
