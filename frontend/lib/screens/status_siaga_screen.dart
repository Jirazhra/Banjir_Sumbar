import 'package:flutter/material.dart';

import '../models/admin_monitoring_station.dart';
import '../models/app_preferences.dart';
import '../services/app_preferences_repository.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import 'curah_hujan_screen.dart';
import 'detail_pos_screen.dart';
import 'donation_screen.dart';

enum _StationSort { highestStatus, name, area }

class StatusSiagaScreen extends StatefulWidget {
  const StatusSiagaScreen({super.key, this.apiClient});

  final MonitoringStationApiClient? apiClient;

  @override
  State<StatusSiagaScreen> createState() => _StatusSiagaScreenState();
}

class _StatusSiagaScreenState extends State<StatusSiagaScreen> {
  late final MonitoringStationApiClient _apiClient =
      widget.apiClient ?? MonitoringStationApiClient();
  final _searchController = TextEditingController();
  List<AdminMonitoringStation> _stations = const [];
  String? _selectedArea;
  String _query = '';
  bool _onlyMonitored = false;
  _StationSort _sort = _StationSort.highestStatus;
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
      final stations = await _apiClient.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = stations
            .where((station) => station.supportsWaterLevel)
            .toList();
        _loading = false;
      });
    } on MonitoringStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Daftar pos gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  List<AdminMonitoringStation> _visibleStations({
    required String selectedArea,
    required Set<String> monitoredIds,
  }) {
    final query = _query.trim().toLowerCase();
    final result = _stations.where((station) {
      final location = '${station.area} ${station.streetName ?? ''}'
          .toLowerCase();
      final matchesArea =
          selectedArea == 'Semua' || station.area == selectedArea;
      final matchesSearch =
          query.isEmpty ||
          '${station.name} $location'.toLowerCase().contains(query);
      return matchesArea &&
          matchesSearch &&
          (!_onlyMonitored || monitoredIds.contains(station.id));
    }).toList();
    switch (_sort) {
      case _StationSort.highestStatus:
        result.sort(
          (a, b) => _statusRank(b.status).compareTo(_statusRank(a.status)),
        );
      case _StationSort.name:
        result.sort((a, b) => a.name.compareTo(b.name));
      case _StationSort.area:
        result.sort((a, b) => a.area.compareTo(b.area));
    }
    return result;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preferences =
        AppPreferencesScope.maybeOf(context)?.value ?? const AppPreferences();
    final defaultRegion = preferences.primaryRegion == 'Seluruh Sumatra Barat'
        ? 'Semua'
        : preferences.primaryRegion;
    final selectedArea = _selectedArea ?? defaultRegion;
    final areas = [
      'Semua',
      ..._stations.map((station) => station.area).toSet(),
    ];
    final stations = _visibleStations(
      selectedArea: selectedArea,
      monitoredIds: preferences.monitoredStationIds.toSet(),
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('warning-back'),
          tooltip: 'Kembali ke beranda',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Status Siaga'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('warning-refresh'),
            tooltip: 'Muat ulang data pos',
            onPressed: _loading ? null : _loadStations,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('warning-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(key: Key('warning-loading')),
            )
          : _error != null
          ? Center(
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
                      _error!,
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
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 940),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2F1FF),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.info_outline, color: AppTheme.primary),
                          SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              'Status dan pengukuran muka air berasal dari data pos di server.',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('warning-search'),
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        hintText: 'Cari nama pos, kota, atau jalan',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        isDense: true,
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
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 46,
                      child: ListView.separated(
                        key: const Key('warning-area-filters'),
                        scrollDirection: Axis.horizontal,
                        itemCount: areas.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final area = areas[index];
                          final selected = area == selectedArea;
                          return ChoiceChip(
                            key: Key(
                              'warning-area-${index == 0 ? 'all' : area}',
                            ),
                            label: Text(area),
                            selected: selected,
                            showCheckmark: false,
                            selectedColor: AppTheme.primary,
                            backgroundColor: const Color(0xFFB9D2EC),
                            labelStyle: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textPrimary,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.normal,
                            ),
                            onSelected: (_) =>
                                setState(() => _selectedArea = area),
                          );
                        },
                      ),
                    ),
                    if (preferences.monitoredStationIds.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      FilterChip(
                        key: const Key('warning-only-monitored'),
                        selected: _onlyMonitored,
                        avatar: const Icon(Icons.visibility_outlined, size: 18),
                        label: const Text('Hanya pos yang dipantau'),
                        onSelected: (value) =>
                            setState(() => _onlyMonitored = value),
                      ),
                    ],
                    const SizedBox(height: 12),
                    DropdownButtonFormField<_StationSort>(
                      key: const Key('warning-sort'),
                      isExpanded: true,
                      initialValue: _sort,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(
                          Icons.swap_vert,
                          color: Color(0xFF159447),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(28)),
                        ),
                        filled: true,
                        fillColor: Colors.white,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: _StationSort.highestStatus,
                          child: Text(
                            'Urutan: tingkat bahaya tertinggi',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: _StationSort.name,
                          child: Text(
                            'Urutan: nama pos A–Z',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: _StationSort.area,
                          child: Text(
                            'Urutan: wilayah A–Z',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: (value) => setState(
                        () => _sort = value ?? _StationSort.highestStatus,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Jumlah pos: ${stations.length}${_onlyMonitored ? ' • hanya pos pantauan' : ''}',
                      key: const Key('warning-count'),
                      style: const TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 8),
                    if (stations.isEmpty)
                      Card(
                        key: const Key('warning-empty-state'),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Text(
                                _stations.isEmpty
                                    ? 'Belum ada pos muka air yang tersedia.'
                                    : 'Tidak ada pos yang cocok dengan pencarian atau filter ini.',
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                key: const Key('warning-empty-refresh'),
                                onPressed: _loadStations,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Muat ulang'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...stations.map(
                        (station) => _StationStatusCard(
                          station: station,
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => LiveDetailPosScreen(
                                stationId: station.id,
                                initialStation: station,
                                apiClient: _apiClient,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    const Text(
                      'Warna status mengikuti status dari server. Jika pengukuran atau ambang belum tersedia, status tidak dapat ditentukan.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ),
      bottomNavigationBar: BottomNavigationBar(
        key: const Key('warning-navigation'),
        currentIndex: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: AppTheme.primary,
        unselectedItemColor: AppTheme.textPrimary,
        onTap: (index) {
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
          if (index == 1) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
            );
          }
          if (index == 2) {
            Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DonationScreen()),
            );
          }
          if (index == 3) {
            Navigator.of(context).pushNamed('/reports');
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.water_drop_outlined),
            label: 'Curah hujan',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.volunteer_activism_outlined),
            label: 'Donasi',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.assignment_outlined),
            label: 'Laporan',
          ),
        ],
      ),
    );
  }
}

class _StationStatusCard extends StatelessWidget {
  const _StationStatusCard({required this.station, required this.onTap});

  final AdminMonitoringStation station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = station.status;
    final measurement = station.waterLevel;
    final location = station.streetName?.trim();
    final locationLine = location == null || location.isEmpty
        ? station.area
        : '${station.area}, $location';
    final measuredAt = measurement == null
        ? 'Waktu pengukuran belum tersedia'
        : _formatWib(measurement.measuredAt);

    return Card(
      key: Key('status-card-${station.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: Color(0xFFADB3BB)),
      ),
      child: InkWell(
        key: Key('status-station-${station.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          station.name,
                          key: Key('status-name-${station.id}'),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '$locationLine • $measuredAt',
                          key: Key('status-location-time-${station.id}'),
                          softWrap: true,
                          style: const TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        measurement == null
                            ? 'Belum tersedia'
                            : '${_formatNumber(measurement.value)} cm',
                        key: Key('status-water-level-${station.id}'),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Tinggi muka air',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                key: Key('status-label-${station.id}'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 9,
                  horizontal: 12,
                ),
                decoration: BoxDecoration(
                  color: _statusColor(status),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Text(
                  _statusName(status),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: status == 'waspada' ? Colors.black : Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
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

int _statusRank(String? status) => switch (status) {
  'bahaya' => 4,
  'siaga' => 3,
  'waspada' => 2,
  'normal' => 1,
  _ => 0,
};

Color _statusColor(String? status) => switch (status) {
  'normal' => const Color(0xFF2E9D5B),
  'waspada' => const Color(0xFFE6B800),
  'siaga' => const Color(0xFFE96512),
  'bahaya' => const Color(0xFFD93636),
  _ => const Color(0xFF687780),
};

String _statusName(String? status) => switch (status) {
  'normal' => 'Normal',
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  _ => 'Status belum tersedia',
};

String _formatNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');

String _formatWib(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  return '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')} WIB';
}
