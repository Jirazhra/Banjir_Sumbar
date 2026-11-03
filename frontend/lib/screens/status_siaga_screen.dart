import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../models/sitaba_station.dart';
import '../services/alert_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../services/sitaba_station_api_client.dart';
import '../theme/app_theme.dart';
import '../utils/sitaba_station_presentation.dart';
import '../utils/sitaba_demo_data.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';
import 'sitaba_detail_pos_screen.dart';

enum _StationSort {
  nameAscending,
  nameDescending,
  newestMeasurement,
  oldestMeasurement,
  highestDemo,
  lowestDemo,
}

class StatusSiagaScreen extends StatefulWidget {
  const StatusSiagaScreen({
    super.key,
    this.sitabaClient,
    this.alertApiClient,
    this.apiClient,
  });
  final SitabaStationApiClient? sitabaClient;
  final AlertApiClient? alertApiClient;
  final MonitoringStationApiClient? apiClient;

  @override
  State<StatusSiagaScreen> createState() => _StatusSiagaScreenState();
}

class _StatusSiagaScreenState extends State<StatusSiagaScreen> {
  late final SitabaStationApiClient _sitabaClient =
      widget.sitabaClient ?? SitabaStationApiClient();
  final _searchController = TextEditingController();
  SitabaStationsResponse? _response;
  String? _selectedArea;
  String _query = '';
  _StationSort _sort = _StationSort.nameAscending;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  Future<void> _loadStations() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _sitabaClient.fetchStations();
      if (!mounted) return;
      setState(() {
        _response = response;
        _loading = false;
      });
    } on SitabaStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Data pos SITABA belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  List<SitabaStation> _visibleStations(List<SitabaStation> source) {
    final rows = source.where((station) {
      final area =
          sitabaAdministrativeArea(station) ?? 'Wilayah belum terverifikasi';
      return (_selectedArea == null || _selectedArea == area) &&
          sitabaNameMatches(station, _query);
    }).toList();
    switch (_sort) {
      case _StationSort.nameAscending:
        rows.sort(
          (a, b) =>
              sitabaDisplayName(a.name).compareTo(sitabaDisplayName(b.name)),
        );
      case _StationSort.nameDescending:
        rows.sort(
          (a, b) =>
              sitabaDisplayName(b.name).compareTo(sitabaDisplayName(a.name)),
        );
      case _StationSort.newestMeasurement:
        rows.sort(
          (a, b) => (b.measuredAt?.millisecondsSinceEpoch ?? -1).compareTo(
            a.measuredAt?.millisecondsSinceEpoch ?? -1,
          ),
        );
      case _StationSort.oldestMeasurement:
        rows.sort(
          (a, b) => (a.measuredAt?.millisecondsSinceEpoch ?? 0).compareTo(
            b.measuredAt?.millisecondsSinceEpoch ?? 0,
          ),
        );
      case _StationSort.highestDemo:
        rows.sort(
          (a, b) => (sitabaDemoFor(b)?.cm ?? -1).compareTo(
            sitabaDemoFor(a)?.cm ?? -1,
          ),
        );
      case _StationSort.lowestDemo:
        rows.sort(
          (a, b) => (sitabaDemoFor(a)?.cm ?? 999999).compareTo(
            sitabaDemoFor(b)?.cm ?? 999999,
          ),
        );
    }
    return rows;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final response = _response;
    final sourceStations = response?.stations ?? const <SitabaStation>[];
    final stations = _visibleStations(sourceStations);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('warning-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Status Siaga'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('warning-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEAF5FF), Color(0xFFF7FBFF), Color(0xFFF2F8FD)],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(child: _StatusSkyDecoration()),
            ),
            if (_loading && response == null)
              const Center(
                child: CircularProgressIndicator(key: Key('status-loading')),
              )
            else if (_error != null && response == null)
              _errorState()
            else
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(
                    children: [
                      if (response != null) _sourceBanner(response),
                      _searchField(),
                      _filterStrip(sourceStations),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                        child: _sortDropdown(),
                      ),
                      if (_error != null && response != null)
                        const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          child: Text(
                            'Pembaruan gagal. Data cache terakhir ditampilkan.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _loadStations,
                          child: ListView(
                            key: const Key('status-station-list'),
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(2, 0, 0, 10),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 4,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: AppTheme.primary,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Jumlah pos: ${stations.length}',
                                      key: const Key('warning-count'),
                                      style: const TextStyle(
                                        color: AppTheme.primary,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (stations.isEmpty)
                                const Card(
                                  key: Key('warning-empty-state'),
                                  child: Padding(
                                    padding: EdgeInsets.all(20),
                                    child: Text(
                                      'Tidak ada pos yang cocok dengan filter atau pencarian.',
                                    ),
                                  ),
                                )
                              else
                                ...stations.map(
                                  (station) => _SitabaStationCard(
                                    station: station,
                                    cacheStale: response?.cacheStale ?? false,
                                    onTap: () => Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => SitabaDetailPosScreen(
                                          station: station,
                                          cacheStale:
                                              response?.cacheStale ?? false,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (stations.any(
                                (station) => sitabaDemoFor(station) != null,
                              ))
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(2, 4, 2, 14),
                                  child: Text(
                                    'water_level SITABA ditampilkan tanpa konversi. Tren berlabel Data Demo; data lama bukan kondisi terkini.',
                                    key: Key('status-data-note'),
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.35,
                                      color: AppTheme.textSecondary,
                                    ),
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
          ],
        ),
      ),
      bottomNavigationBar: AppBottomNavigationBar(
        key: const Key('warning-navigation'),
        currentIndex: 0,
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 1) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
            );
          } else if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
            );
          } else if (index == 3) {
            Navigator.of(context).pushNamed('/reports');
          }
        },
      ),
    );
  }

  Widget _errorState() => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 44,
            color: AppTheme.primary,
          ),
          const SizedBox(height: 12),
          Text(
            _error ?? 'Data SITABA belum dapat dimuat.',
            key: const Key('warning-error'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('warning-retry'),
            onPressed: _loadStations,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );

  Widget _sourceBanner(SitabaStationsResponse response) => Container(
    margin: const EdgeInsets.fromLTRB(16, 14, 16, 4),
    padding: const EdgeInsets.fromLTRB(18, 12, 12, 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFE6F3FF), Color(0xFFD8ECFF)],
      ),
      borderRadius: BorderRadius.circular(22),
      boxShadow: const [
        BoxShadow(
          color: Color(0x120B5797),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: Stack(
      children: [
        const Positioned.fill(
          child: IgnorePointer(child: _BannerWaveDecoration()),
        ),
        Row(
          children: [
            const Icon(Icons.waves_rounded, color: AppTheme.primary, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Sumber pos: SITABA',
                    key: Key('sitaba-source-banner'),
                    style: TextStyle(
                      color: Color(0xFF173A5D),
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                  if (response.manager.trim().isNotEmpty)
                    Text(
                      response.manager,
                      maxLines: 1,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              key: const Key('warning-refresh'),
              tooltip: 'Perbarui data SITABA',
              onPressed: _loading ? null : _loadStations,
              icon: const Icon(Icons.refresh_rounded),
              color: AppTheme.primary,
              iconSize: 28,
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xBFFFFFFF),
                minimumSize: const Size(46, 46),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _searchField() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
    child: Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            color: Color(0x100B5797),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: TextField(
        key: const Key('warning-search'),
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        style: const TextStyle(fontSize: 16, color: AppTheme.textPrimary),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search, color: AppTheme.textSecondary),
          hintText: 'Cari nama pos',
          hintStyle: const TextStyle(
            fontSize: 16,
            color: AppTheme.textSecondary,
          ),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            vertical: 16,
            horizontal: 16,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22),
            borderSide: const BorderSide(color: Color(0xFFB7CBE0), width: 1.4),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22),
            borderSide: const BorderSide(color: AppTheme.primary, width: 1.7),
          ),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      ),
    ),
  );

  Widget _filterStrip(List<SitabaStation> stations) {
    final areas =
        stations
            .map(sitabaAdministrativeArea)
            .whereType<String>()
            .toSet()
            .toList()
          ..sort();
    final entries = <String?>[
      null,
      ...areas,
      if (stations.any((station) => sitabaAdministrativeArea(station) == null))
        'Wilayah belum terverifikasi',
    ];
    return SizedBox(
      height: 58,
      child: ScrollConfiguration(
        behavior: const MaterialScrollBehavior().copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
          },
        ),
        child: ListView.separated(
          key: const Key('warning-area-filters'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
          scrollDirection: Axis.horizontal,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 9),
          itemBuilder: (context, index) {
            final area = entries[index];
            final selected = area == _selectedArea;
            return ChoiceChip(
              key: Key(
                'warning-area-${area == null
                    ? 'all'
                    : area == 'Wilayah belum terverifikasi'
                    ? '__unverified__'
                    : area}',
              ),
              label: Text(area ?? 'Semua'),
              selected: selected,
              showCheckmark: false,
              selectedColor: AppTheme.primary,
              backgroundColor: const Color(0xFFD5E9FC),
              side: BorderSide(
                color: selected ? AppTheme.primary : const Color(0xFFC4DDF4),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              labelStyle: TextStyle(
                fontSize: 15,
                color: selected ? Colors.white : const Color(0xFF173A5D),
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) => setState(() => _selectedArea = area),
            );
          },
        ),
      ),
    );
  }

  Widget _sortDropdown() => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: const Color(0xFFC7D7E7), width: 1.2),
      boxShadow: const [
        BoxShadow(
          color: Color(0x100B5797),
          blurRadius: 8,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: DropdownButtonFormField<_StationSort>(
      key: const Key('warning-sort'),
      isExpanded: true,
      initialValue: _sort,
      iconSize: 21,
      decoration: InputDecoration(
        prefixIcon: const Icon(Icons.swap_vert, color: Color(0xFF167E78)),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 42,
          minHeight: 48,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 12,
        ),
      ),
      items: const [
        DropdownMenuItem(
          value: _StationSort.nameAscending,
          child: Text('Urutan: nama pos A–Z'),
        ),
        DropdownMenuItem(
          value: _StationSort.nameDescending,
          child: Text('Urutan: nama pos Z–A'),
        ),
        DropdownMenuItem(
          value: _StationSort.newestMeasurement,
          child: Text('Urutan: pengukuran terbaru'),
        ),
        DropdownMenuItem(
          value: _StationSort.oldestMeasurement,
          child: Text('Urutan: pengukuran terlama'),
        ),
        DropdownMenuItem(
          value: _StationSort.highestDemo,
          child: Text('Urutan: air tertinggi (demo)'),
        ),
        DropdownMenuItem(
          value: _StationSort.lowestDemo,
          child: Text('Urutan: air terendah (demo)'),
        ),
      ],
      onChanged: (value) =>
          setState(() => _sort = value ?? _StationSort.nameAscending),
    ),
  );
}

class _SitabaStationCard extends StatelessWidget {
  const _SitabaStationCard({
    required this.station,
    required this.cacheStale,
    required this.onTap,
  });
  final SitabaStation station;
  final bool cacheStale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final demo = sitabaDemoFor(station);
    final isOld = cacheStale || station.measurementStale;
    final rawStatus = station.status?.trim() ?? '';
    final status = rawStatus.isEmpty
        ? 'Status belum tersedia'
        : _formatStatusLabel(rawStatus);
    final statusColor = sitabaStatusColor(station.status);
    final statusTextColor = sitabaStatusTextColor(station.status);
    final measured = station.measuredAt == null
        ? 'Waktu belum tersedia'
        : '${_formatDateTime(station.measuredAt!)} WIB';
    final level = station.waterLevel?.toString() ?? 'Belum tersedia';
    return Card(
      key: Key('status-card-${station.id}'),
      margin: const EdgeInsets.only(bottom: 14),
      color: Colors.white,
      elevation: 3,
      shadowColor: const Color(0x1D17629C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFDCE7F1)),
      ),
      child: InkWell(
        key: Key('status-open-detail-${station.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
              final compact = constraints.maxWidth < 340 || textScale > 1.2;
              final reading = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: _levelPill(level)),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.chevron_right,
                    size: 25,
                    color: Color(0xFF173A5D),
                  ),
                ],
              );
              final trend = demo == null
                  ? const Text(
                      '—',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  : _trend(demo);

              return Stack(
                children: [
                  const Positioned.fill(
                    child: IgnorePointer(child: _StationCardWaveDecoration()),
                  ),
                  Positioned(
                    left: 0,
                    top: 20,
                    bottom: 20,
                    child: Container(
                      width: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF3340),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (compact) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _stationName()),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.chevron_right,
                                size: 25,
                                color: Color(0xFF173A5D),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          _stationMetadata(measured),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: reading,
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 3, right: 4),
                              child: trend,
                            ),
                          ),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _stationName(),
                                    const SizedBox(height: 7),
                                    _stationMetadata(measured),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  reading,
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      top: 3,
                                      right: 4,
                                    ),
                                    child: trend,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (isOld)
                              _badge(
                                key: Key('status-stale-${station.id}'),
                                label: 'Data lama',
                                background: const Color(0xFFFFEDC8),
                                foreground: const Color(0xFF81500B),
                              ),
                            if (demo != null)
                              _badge(
                                key: Key('status-demo-${station.id}'),
                                label: 'Data Demo',
                                background: const Color(0xFFE8F2FF),
                                foreground: const Color(0xFF145A92),
                              ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        Container(
                          key: Key('status-label-${station.id}'),
                          width: double.infinity,
                          constraints: const BoxConstraints(minHeight: 40),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                statusColor,
                                Color.lerp(statusColor, Colors.black, 0.08)!,
                              ],
                            ),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.warning_amber_rounded,
                                color: statusTextColor,
                                size: 19,
                              ),
                              const SizedBox(width: 7),
                              Flexible(
                                child: Text(
                                  status,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: statusTextColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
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
        ),
      ),
    );
  }

  Widget _stationName() => Text(
    sitabaDisplayName(station.name),
    key: Key('status-name-${station.id}'),
    style: const TextStyle(
      fontSize: 17,
      height: 1.25,
      fontWeight: FontWeight.w800,
      color: Color(0xFF142A3D),
    ),
  );

  Widget _stationMetadata(String measured) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            sitabaAdministrativeArea(station) == null
                ? Icons.business_outlined
                : Icons.location_on,
            size: 18,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              sitabaAdministrativeArea(station) ??
                  (station.manager.trim().isEmpty
                      ? 'Wilayah belum terverifikasi'
                      : 'Wilayah belum terverifikasi · ${station.manager}'),
              key: Key('status-location-${station.id}'),
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 5),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.calendar_month_outlined,
            size: 18,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              measured,
              key: Key('status-location-time-${station.id}'),
              style: const TextStyle(
                fontSize: 14,
                color: AppTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _level(String value, {bool alignEnd = false}) => Text(
    value,
    key: Key('status-water-level-${station.id}'),
    textAlign: alignEnd ? TextAlign.end : TextAlign.start,
    style: const TextStyle(
      fontSize: 23,
      height: 1.15,
      fontWeight: FontWeight.w800,
      color: Color(0xFF142A3D),
    ),
  );

  Widget _levelPill(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
    decoration: BoxDecoration(
      color: const Color(0xFFDCEEFF),
      borderRadius: BorderRadius.circular(24),
    ),
    child: _level(value, alignEnd: true),
  );

  Widget _trend(SitabaDemoData demo) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(demo.trendIcon, size: 22, color: demo.trendColor),
      const SizedBox(width: 4),
      Text(
        demo.trend,
        key: Key('status-trend-${station.id}'),
        style: TextStyle(
          color: demo.trendColor,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );

  Widget _badge({
    required Key key,
    required String label,
    required Color background,
    required Color foreground,
  }) => Container(
    key: key,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: foreground,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

String _formatDateTime(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  const months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final day = value.day.toString().padLeft(2, '0');
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$day ${months[value.month - 1]} ${value.year} · $hour.$minute';
}

String _formatStatusLabel(String status) {
  final match = RegExp(
    r'^\s*siaga\s*([1-4])\s*$',
    caseSensitive: false,
  ).firstMatch(status);
  return match == null ? status : 'Siaga ${match.group(1)}';
}

class _StationCardWaveDecoration extends StatelessWidget {
  const _StationCardWaveDecoration();

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _StationCardWavePainter(),
    child: const SizedBox.expand(),
  );
}

class _StationCardWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final first = Path()
      ..moveTo(0, size.height * .72)
      ..cubicTo(
        size.width * .2,
        size.height * .82,
        size.width * .34,
        size.height * .92,
        size.width * .55,
        size.height * .82,
      )
      ..cubicTo(
        size.width * .76,
        size.height * .7,
        size.width * .82,
        size.height * .55,
        size.width,
        size.height * .62,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(first, Paint()..color = const Color(0x167CC1F2));

    final second = Path()
      ..moveTo(0, size.height * .88)
      ..cubicTo(
        size.width * .24,
        size.height * .78,
        size.width * .38,
        size.height * .98,
        size.width * .65,
        size.height * .88,
      )
      ..cubicTo(
        size.width * .82,
        size.height * .82,
        size.width * .9,
        size.height * .68,
        size.width,
        size.height * .78,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(second, Paint()..color = const Color(0x1074B8EF));
  }

  @override
  bool shouldRepaint(covariant _StationCardWavePainter oldDelegate) => false;
}

class _StatusSkyDecoration extends StatelessWidget {
  const _StatusSkyDecoration();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _StatusSkyPainter());
}

class _StatusSkyPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final upper = Path()
      ..moveTo(0, size.height * .72)
      ..cubicTo(
        size.width * .24,
        size.height * .65,
        size.width * .6,
        size.height * .82,
        size.width,
        size.height * .68,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(upper, Paint()..color = const Color(0x1076B9EF));
    final lower = Path()
      ..moveTo(0, size.height * .9)
      ..cubicTo(
        size.width * .34,
        size.height * .8,
        size.width * .72,
        size.height * .97,
        size.width,
        size.height * .84,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(lower, Paint()..color = const Color(0x0D4F9BDD));
  }

  @override
  bool shouldRepaint(covariant _StatusSkyPainter oldDelegate) => false;
}

class _BannerWaveDecoration extends StatelessWidget {
  const _BannerWaveDecoration();

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _BannerWavePainter());
}

class _BannerWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .55, size.height)
      ..cubicTo(
        size.width * .72,
        size.height * .92,
        size.width * .77,
        size.height * .18,
        size.width * .88,
        size.height * .28,
      )
      ..cubicTo(
        size.width * .93,
        size.height * .34,
        size.width * .95,
        size.height * .5,
        size.width,
        size.height * .58,
      )
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = const Color(0x2256A9E5));
  }

  @override
  bool shouldRepaint(covariant _BannerWavePainter oldDelegate) => false;
}
