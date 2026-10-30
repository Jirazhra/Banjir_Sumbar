import 'package:flutter/material.dart';

import '../models/admin_monitoring_station.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import 'detail_pos_screen.dart';

class CurahHujanScreen extends StatefulWidget {
  const CurahHujanScreen({super.key, this.apiClient});

  final MonitoringStationApiClient? apiClient;

  @override
  State<CurahHujanScreen> createState() => _CurahHujanScreenState();
}

enum _RainfallTypeFilter { all, arr, combined }

class _CurahHujanScreenState extends State<CurahHujanScreen> {
  late final MonitoringStationApiClient _apiClient =
      widget.apiClient ?? MonitoringStationApiClient();
  final _searchController = TextEditingController();
  List<AdminMonitoringStation> _stations = const [];
  String _query = '';
  String _city = 'Semua wilayah';
  _RainfallTypeFilter _typeFilter = _RainfallTypeFilter.all;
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
            .where((station) => station.supportsRainfall)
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

  List<String> get _areas => [
    'Semua wilayah',
    ..._stations.map((station) => station.area).toSet(),
  ];

  List<AdminMonitoringStation> get _visibleStations {
    final query = _query.trim().toLowerCase();
    final stations = _stations.where((station) {
      final location = '${station.area} ${station.streetName ?? ''}';
      final matchesArea = _city == 'Semua wilayah' || station.area == _city;
      final matchesSearch =
          query.isEmpty ||
          '${station.name} $location'.toLowerCase().contains(query);
      final matchesType = switch (_typeFilter) {
        _RainfallTypeFilter.all => station.supportsRainfall,
        _RainfallTypeFilter.arr => station.stationType == 'arr',
        _RainfallTypeFilter.combined => station.stationType == 'awlr_arr',
      };
      return matchesArea && matchesSearch && matchesType;
    }).toList();
    stations.sort((a, b) => a.name.compareTo(b.name));
    return stations;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final records = _visibleStations;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('rainfall-back'),
          tooltip: 'Kembali ke beranda',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Curah Hujan'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('rainfall-refresh'),
            tooltip: 'Muat ulang data pos',
            onPressed: _loading ? null : _loadStations,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('rainfall-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(key: Key('rainfall-loading')),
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
                      key: const Key('rainfall-error'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('rainfall-retry'),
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
                constraints: const BoxConstraints(maxWidth: 840),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                  children: [
                    SegmentedButton<_RainfallTypeFilter>(
                      key: const Key('rainfall-type-filter'),
                      segments: const [
                        ButtonSegment(
                          value: _RainfallTypeFilter.all,
                          label: Text('Semua'),
                          icon: Icon(Icons.water_drop_outlined),
                        ),
                        ButtonSegment(
                          value: _RainfallTypeFilter.arr,
                          label: Text('ARR'),
                        ),
                        ButtonSegment(
                          value: _RainfallTypeFilter.combined,
                          label: Text('Gabungan'),
                        ),
                      ],
                      selected: {_typeFilter},
                      onSelectionChanged: (selection) =>
                          setState(() => _typeFilter = selection.first),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      'Curah Hujan',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 5),
                    const Text(
                      'Pengamatan curah hujan (mm) • Sumatra Barat',
                      style: TextStyle(color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 18),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final search = TextField(
                          key: const Key('rainfall-search'),
                          controller: _searchController,
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Cari pos atau lokasi',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                          onChanged: (value) => setState(() => _query = value),
                        );
                        final dropdown = DropdownButtonFormField<String>(
                          key: const Key('rainfall-city-filter'),
                          initialValue: _city,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            isDense: true,
                            labelText: 'Wilayah',
                          ),
                          items: _areas
                              .map(
                                (area) => DropdownMenuItem(
                                  value: area,
                                  child: Text(
                                    area,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _city = value ?? 'Semua wilayah'),
                        );
                        if (constraints.maxWidth < 560) {
                          return Column(
                            children: [
                              search,
                              const SizedBox(height: 10),
                              dropdown,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(flex: 3, child: search),
                            const SizedBox(width: 12),
                            Expanded(flex: 2, child: dropdown),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Menampilkan ${records.length} dari ${_stations.length} lokasi',
                            key: const Key('rainfall-count'),
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                        const Text(
                          'Urutan: nama pos A–Z',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    if (records.isEmpty)
                      Card(
                        key: const Key('rainfall-empty-state'),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Column(
                            children: [
                              Text(
                                _stations.isEmpty
                                    ? 'Belum ada pos pengamatan hujan yang tersedia.'
                                    : 'Tidak ada pos yang cocok dengan pencarian atau filter ini.',
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                key: const Key('rainfall-empty-refresh'),
                                onPressed: _loadStations,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Muat ulang'),
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      ...records.map(
                        (record) => _RainfallCard(
                          record: record,
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => LiveDetailPosScreen(
                                stationId: record.id,
                                initialStation: record,
                                apiClient: _apiClient,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    const Text(
                      'Periode akumulasi belum ditentukan. Nilai ditampilkan sebagai pengamatan, tanpa penjumlahan atau kategori intensitas.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _RainfallCard extends StatelessWidget {
  const _RainfallCard({required this.record, required this.onTap});

  final AdminMonitoringStation record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final measurement = record.rainfall;
    final street = record.streetName?.trim();
    final location = street == null || street.isEmpty
        ? record.area
        : '${record.area}, $street';
    final measuredAt = measurement == null
        ? 'Waktu pengukuran belum tersedia'
        : _formatWib(measurement.measuredAt);

    return Card(
      key: Key('rainfall-card-${record.id}'),
      color: const Color(0xFFD7E9FC),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        key: Key('rainfall-station-${record.id}'),
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: Colors.white,
          child: Icon(Icons.water_drop_outlined, color: AppTheme.primary),
        ),
        title: Text(
          record.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text('$location • $measuredAt'),
        trailing: Text(
          measurement == null
              ? 'Belum ada pengukuran'
              : '${_formatNumber(measurement.value)} mm',
          textAlign: TextAlign.end,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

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
