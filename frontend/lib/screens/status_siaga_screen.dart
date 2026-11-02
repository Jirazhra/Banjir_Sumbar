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
      final area = sitabaDemoFor(station)?.area ?? 'Wilayah lainnya';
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
      body: _loading && response == null
          ? const Center(
              child: CircularProgressIndicator(key: Key('status-loading')),
            )
          : _error != null && response == null
          ? _errorState()
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Column(
                  children: [
                    if (response != null) _sourceBanner(response),
                    _searchField(),
                    _filterStrip(sourceStations),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                      child: _sortDropdown(),
                    ),
                    if (_error != null && response != null)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Pembaruan gagal. Data cache terakhir ditampilkan.',
                        ),
                      ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: _loadStations,
                        child: ListView(
                          key: const Key('status-station-list'),
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                'Jumlah pos: ${stations.length}',
                                key: const Key('warning-count'),
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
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
                            const Padding(
                              padding: EdgeInsets.fromLTRB(2, 12, 2, 12),
                              child: Text(
                                'SIMULASI AKADEMIK: angka cm, tren, dan pengelompokan wilayah adalah contoh untuk tugas kuliah, bukan pengukuran SITABA. Nama pos dan status Siaga berasal dari SITABA. Data lama tidak menunjukkan kondisi terkini.',
                                key: Key('status-data-note'),
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.4,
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
    margin: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFFE2F1FF),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.water_outlined, color: AppTheme.primary),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Sumber pos: SITABA',
            key: Key('sitaba-source-banner'),
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
          ),
        ),
        IconButton(
          key: const Key('warning-refresh'),
          tooltip: 'Perbarui data',
          visualDensity: VisualDensity.compact,
          onPressed: _loading ? null : _loadStations,
          icon: const Icon(Icons.refresh, color: AppTheme.primary),
        ),
      ],
    ),
  );

  Widget _searchField() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
    child: SizedBox(
      height: 46,
      child: TextField(
        key: const Key('warning-search'),
        controller: _searchController,
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: 'Cari nama pos',
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 8),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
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
            .map((s) => sitabaDemoFor(s)?.area ?? 'Wilayah lainnya')
            .toSet()
            .toList()
          ..sort();
    final preferred = <String>[
      'Kota Padang',
      'Kota Bukittinggi',
      'Kota Payakumbuh',
      'Kota Pariaman',
    ];
    final entries = <String?>[
      null,
      ...preferred,
      ...areas.where((area) => !preferred.contains(area)),
    ];
    return SizedBox(
      height: 52,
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          scrollDirection: Axis.horizontal,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final area = entries[index];
            final selected = area == _selectedArea;
            return ChoiceChip(
              key: Key('warning-area-${area ?? 'all'}'),
              label: Text(area ?? 'Semua'),
              selected: selected,
              showCheckmark: false,
              selectedColor: AppTheme.primary,
              backgroundColor: const Color(0xFFB9D2EC),
              labelStyle: TextStyle(
                color: selected ? Colors.white : const Color(0xFF132536),
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) => setState(() => _selectedArea = area),
            );
          },
        ),
      ),
    );
  }

  Widget _sortDropdown() => DropdownButtonFormField<_StationSort>(
    key: const Key('warning-sort'),
    isExpanded: true,
    initialValue: _sort,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.swap_vert, color: Color(0xFF159447)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFF8B98A5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: Color(0xFF8B98A5)),
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
    final status = station.status?.trim().isNotEmpty == true
        ? station.status!.trim()
        : 'Status belum tersedia';
    final measured = station.measuredAt == null
        ? 'Waktu belum tersedia'
        : '${_formatDateTime(station.measuredAt!)} WIB';
    final level = demo == null ? '—' : '${demo.cm} cm';
    return Card(
      key: Key('status-card-${station.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      color: Colors.white,
      elevation: 1.3,
      shadowColor: const Color(0x22000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0xFFD0D7DE)),
      ),
      child: InkWell(
        key: Key('status-open-detail-${station.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      sitabaDisplayName(station.name),
                      key: Key('status-name-${station.id}'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF142A3D),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    level,
                    key: Key('status-water-level-${station.id}'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF142A3D),
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 22),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${demo?.area ?? station.manager} · $measured',
                      key: Key('status-location-time-${station.id}'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  if (demo != null) ...[
                    Icon(demo.trendIcon, size: 18, color: demo.trendColor),
                    const SizedBox(width: 3),
                    Text(
                      demo.trend,
                      style: TextStyle(
                        color: demo.trendColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
              if (isOld) ...[
                const SizedBox(height: 5),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    key: Key('status-stale-${station.id}'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE7C2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Data lama',
                      style: TextStyle(
                        color: Color(0xFF8A4B08),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Container(
                key: Key('status-label-${station.id}'),
                width: double.infinity,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: sitabaStatusColor(station.status),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: sitabaStatusTextColor(station.status),
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatDateTime(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  final day = value.day.toString().padLeft(2, '0');
  final hour = value.hour.toString().padLeft(2, '0');
  final minute = value.minute.toString().padLeft(2, '0');
  return '$day ${months[value.month - 1]} ${value.year} $hour:$minute';
}
