import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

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
    body: Center(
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

class _WeatherCardState extends State<_WeatherCard> {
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
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
      decoration: BoxDecoration(
        color: const Color(0xFF2184E6),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 6,
            offset: Offset(0, 3),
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
                size: 30,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  preference?.weatherLocationName ?? 'Belakang Pondok, Padang Selatan, Kota Padang, Sumatera Barat',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      slot == null
                          ? '--\u00B0C'
                          : slot.temperatureMinCelsius != null &&
                                slot.temperatureMaxCelsius != null
                          ? '${slot.temperatureMinCelsius!.round()}\u00B0–${slot.temperatureMaxCelsius!.round()}\u00B0C'
                          : slot.temperatureCelsius == null
                          ? '--\u00B0C'
                          : '${slot.temperatureCelsius}\u00B0C',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      slot?.description ??
                          (_error ?? 'Prakiraan sedang dimuat'),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_error != null)
                      TextButton(
                        onPressed: () => _load(_loadedCode ?? '13.71.01.1001'),
                        child: const Text('Coba lagi'),
                      ),
                    if (slot != null)
                      Text(
                        'Berlaku ${slot.localDateTime.hour.toString().padLeft(2, '0')}:${slot.localDateTime.minute.toString().padLeft(2, '0')} WIB \u00B7 ${slot.source}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    if (_weather?.stale == true)
                      Text(
                        'Data tersimpan \u00B7 diperbarui ${_homeWibClock(_weather!.fetchedAt)} WIB',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              if (slot != null)
                Image.asset(
                  weatherConditionAsset(slot.condition),
                  width: 80,
                  height: 80,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _WeatherAction(
                  icon: Icons.map_outlined,
                  label: 'Peta',
                  onTap: widget.onMap,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WeatherAction(
                  icon: Icons.videocam_outlined,
                  label: 'CCTV',
                  onTap: widget.onCctv,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _WeatherAction(
                  icon: Icons.call_outlined,
                  label: 'Darurat',
                  onTap: widget.onEmergency,
                ),
              ),
            ],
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
      side: BorderSide.none,
    ),
    icon: Icon(icon, size: 17),
    label: Text(label, overflow: TextOverflow.ellipsis),
  );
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
      color: const Color(0xFFF7C7C4),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFFD99A96)),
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
        title: const Text(
          'Status siaga banjir',
          style: TextStyle(
            color: Color(0xFFC92D22),
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(color: Color(0xFF9C322B)),
        ),
        trailing: const Icon(Icons.chevron_right),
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
      color: const Color(0xFF82CAD5),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(28),
        side: const BorderSide(color: Color(0xFF62AEB9)),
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
          backgroundColor: Color(0xFF9AD7E0),
          child: Icon(
            Icons.home_work_outlined,
            color: AppTheme.primary,
            size: 30,
          ),
        ),
        title: const Text(
          'Titik Evakuasi',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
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
    this.seeAllKey,
    this.seeAllLabel = 'Lihat semua',
  });
  final String title;
  final VoidCallback onSeeAll;
  final Key? seeAllKey;
  final String seeAllLabel;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
        ),
      ),
      TextButton(
        key: seeAllKey,
        onPressed: onSeeAll,
        child: Row(
          children: [Text(seeAllLabel), const Icon(Icons.chevron_right)],
        ),
      ),
    ],
  );
}

String _homeWibClock(DateTime value) {
  final wib = value.toUtc().add(const Duration(hours: 7));
  return '${wib.hour.toString().padLeft(2, '0')}:${wib.minute.toString().padLeft(2, '0')}';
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
    final weather = _weather;
    if (weather == null) {
      return SizedBox(
        key: const Key('home-forecast-strip'),
        height: 154,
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
      height: 154,
      child: ScrollConfiguration(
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
              _buildDayCard(days[i], i, widget.onTap),
          ],
        ),
      ),
    );
  }

  Widget _buildDayCard(DateTime day, int index, VoidCallback onTap) {
    final slots = _weather!.slots
        .where(
          (slot) =>
              slot.localDateTime.year == day.year &&
              slot.localDateTime.month == day.month &&
              slot.localDateTime.day == day.day,
        )
        .toList();
    if (slots.isEmpty) {
      return Card(
        color: const Color(0xFFE1EAF3),
        margin: const EdgeInsets.only(right: 10),
        child: SizedBox(
          width: 116,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Text(_forecastWeekday(day.weekday)),
              const Icon(Icons.cloud_outlined, size: 36, color: Colors.grey),
              const Text(
                'Belum tersedia',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
              const Text(
                'Sumber belum tersedia',
                style: TextStyle(fontSize: 10),
              ),
            ],
          ),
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
    return InkWell(
      key: Key('home-forecast-card-$index'),
      onTap: onTap,
      child: Card(
        color: index == 0 ? const Color(0xFF78B8F0) : const Color(0xFFB5D2F2),
        margin: const EdgeInsets.only(right: 10),
        child: SizedBox(
          width: 116,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              Text(dateLabel),
              Image.asset(
                weatherConditionAsset(representative.condition),
                width: 36,
                height: 36,
              ),
              Text(range, style: const TextStyle(fontSize: 16)),
              Text(source, style: const TextStyle(fontSize: 13)),
            ],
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
  Widget build(BuildContext context) => SizedBox(
    key: const Key('home-news-strip'),
    height: 260,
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
                NewsArticleCard(news: _items[i], index: i),
            ],
          ),
  );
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
