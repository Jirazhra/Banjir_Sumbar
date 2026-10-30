import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/admin_monitoring_station.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';
import 'detail_pos_screen.dart';

enum _StationType { awlr, arr, combined, cctv }

class PetaStasiunScreen extends StatefulWidget {
  const PetaStasiunScreen({super.key, this.openCctv = false, this.apiClient});

  final bool openCctv;
  final MonitoringStationApiClient? apiClient;

  @override
  State<PetaStasiunScreen> createState() => _PetaStasiunScreenState();
}

class _PetaStasiunScreenState extends State<PetaStasiunScreen> {
  static const _tabs = ['AWLR', 'ARR', 'Gabungan', 'CCTV'];
  final _mapController = MapController();
  final _searchController = TextEditingController();
  late final MonitoringStationApiClient _apiClient =
      widget.apiClient ?? MonitoringStationApiClient();
  late _StationType _type = widget.openCctv
      ? _StationType.cctv
      : _StationType.awlr;
  String _query = '';
  String? _selectedId;
  List<AdminMonitoringStation> _stations = const [];
  String? _error;
  bool _loading = true;
  bool _tileError = false;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  Future<void> _loadStations() async {
    final previousSelection = _selectedId == null
        ? null
        : _stations.where((station) => station.id == _selectedId).firstOrNull;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final stations = await _apiClient.fetchStations();
      if (!mounted) return;
      final typeMatches = _filterType(stations);
      final nextSelectedId =
          typeMatches.any((station) => station.id == _selectedId)
          ? _selectedId
          : typeMatches.firstOrNull?.id;
      final nextSelection = nextSelectedId == null
          ? null
          : typeMatches
                .where((station) => station.id == nextSelectedId)
                .firstOrNull;
      setState(() {
        _stations = stations;
        _selectedId = nextSelectedId;
        _loading = false;
      });
      if (nextSelection != null &&
          (previousSelection == null ||
              previousSelection.id != nextSelection.id ||
              previousSelection.latitude != nextSelection.latitude ||
              previousSelection.longitude != nextSelection.longitude)) {
        final selectionToCenter = nextSelection;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _selectedId != selectionToCenter.id) return;
          try {
            _mapController.move(
              LatLng(selectionToCenter.latitude, selectionToCenter.longitude),
              _mapController.camera.zoom,
            );
          } catch (_) {
            // The map may not be attached yet while the first request resolves.
          }
        });
      }
    } on MonitoringStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Daftar pos gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  List<AdminMonitoringStation> _filterType(
    List<AdminMonitoringStation> stations,
  ) => stations.where((station) {
    switch (_type) {
      case _StationType.awlr:
        return station.stationType == 'awlr';
      case _StationType.arr:
        return station.stationType == 'arr';
      case _StationType.combined:
        return station.stationType == 'awlr_arr';
      case _StationType.cctv:
        return station.stationType == 'cctv';
    }
  }).toList();

  List<AdminMonitoringStation> get _matches {
    final query = _query.trim().toLowerCase();
    return _filterType(_stations).where((station) {
      return query.isEmpty ||
          '${station.name} ${station.area} ${station.streetName ?? ''}'
              .toLowerCase()
              .contains(query);
    }).toList();
  }

  AdminMonitoringStation? get _selected {
    for (final station in _matches) {
      if (station.id == _selectedId) return station;
    }
    return null;
  }

  void _select(AdminMonitoringStation? station) {
    setState(() => _selectedId = station?.id);
    if (station != null) {
      _mapController.move(LatLng(station.latitude, station.longitude), 10);
    }
  }

  void _changeType(_StationType type) {
    setState(() {
      _type = type;
      _selectedId = null;
      _query = '';
      _searchController.clear();
    });
  }

  Future<void> _openDetail(AdminMonitoringStation station) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LiveDetailPosScreen(
          stationId: station.id,
          initialStation: station,
          apiClient: _apiClient,
        ),
      ),
    );
    if (mounted) await _loadStations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    final selection = _selected;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('station-map-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Peta Stasiun'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('station-map-refresh'),
            tooltip: 'Muat ulang data pos',
            onPressed: _loading ? null : _loadStations,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            key: const Key('station-map-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                SegmentedButton<_StationType>(
                  key: const Key('station-map-type-tabs'),
                  segments: const [
                    ButtonSegment(
                      value: _StationType.awlr,
                      label: Text('AWLR'),
                    ),
                    ButtonSegment(value: _StationType.arr, label: Text('ARR')),
                    ButtonSegment(
                      value: _StationType.combined,
                      label: Text('Gabungan'),
                    ),
                    ButtonSegment(
                      value: _StationType.cctv,
                      label: Text('CCTV'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (value) => _changeType(value.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('station-map-search'),
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: InputDecoration(
                    hintText: 'Cari nama stasiun atau wilayah',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                  ),
                ),
                if (_query.trim().isNotEmpty && matches.isNotEmpty)
                  Card(
                    margin: const EdgeInsets.only(top: 6),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 150),
                      child: ListView(
                        shrinkWrap: true,
                        children: matches
                            .map(
                              (station) => ListTile(
                                key: Key('station-search-result-${station.id}'),
                                dense: true,
                                selected: station.id == _selectedId,
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  color: AppTheme.primary,
                                ),
                                title: Text(
                                  station.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  station.area,
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onTap: () => _select(station),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  key: const Key('station-map-view'),
                  mapController: _mapController,
                  options: const MapOptions(
                    initialCenter: LatLng(-0.65, 100.35),
                    initialZoom: 7.1,
                    minZoom: 5,
                    maxZoom: 17,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.example.banjir_sumbar',
                      maxNativeZoom: 19,
                      errorTileCallback: (tile, error, stackTrace) {
                        if (mounted && !_tileError) {
                          setState(() => _tileError = true);
                        }
                      },
                    ),
                    MarkerLayer(
                      markers: matches.map((station) {
                        final isSelected = station.id == selection?.id;
                        return Marker(
                          point: LatLng(station.latitude, station.longitude),
                          width: 48,
                          height: 54,
                          child: Semantics(
                            button: true,
                            label:
                                '${station.name}, ${station.area}, ${_statusLabel(station.status)}',
                            child: GestureDetector(
                              key: Key('station-marker-${station.id}'),
                              onTap: () => _select(station),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: isSelected ? 38 : 32,
                                    height: isSelected ? 38 : 32,
                                    decoration: BoxDecoration(
                                      color: _statusColor(station.status),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected
                                            ? AppTheme.primary
                                            : Colors.white,
                                        width: isSelected ? 4 : 2,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black38,
                                          blurRadius: 5,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      station.stationType == 'cctv'
                                          ? Icons.videocam_outlined
                                          : Icons.water,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_drop_down,
                                    size: 14,
                                    color: AppTheme.primary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    RichAttributionWidget(
                      alignment: AttributionAlignment.bottomRight,
                      attributions: [
                        TextSourceAttribution('© OpenStreetMap contributors'),
                      ],
                    ),
                  ],
                ),
                if (_tileError)
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 12,
                    child: Material(
                      color: const Color(0xFFFFF3CD),
                      borderRadius: BorderRadius.circular(10),
                      child: const Padding(
                        padding: EdgeInsets.all(10),
                        child: Text(
                          'Sebagian peta gagal dimuat. Periksa koneksi internet lalu coba geser atau buka kembali halaman.',
                        ),
                      ),
                    ),
                  ),
                if (_loading ||
                    _error != null ||
                    _stations.isEmpty ||
                    matches.isEmpty)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Colors.white.withValues(alpha: 0.78),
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
                                      Text('Memuat pos dari server…'),
                                    ],
                                  )
                                : _error != null
                                ? Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.cloud_off_outlined,
                                        color: AppTheme.primary,
                                        size: 38,
                                      ),
                                      const SizedBox(height: 8),
                                      SizedBox(
                                        width: 300,
                                        child: Text(
                                          _error!,
                                          key: const Key('station-map-error'),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      FilledButton.icon(
                                        key: const Key('station-map-retry'),
                                        onPressed: _loadStations,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Coba lagi'),
                                      ),
                                    ],
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _stations.isEmpty
                                            ? Icons.sensors_off_outlined
                                            : Icons.search_off_outlined,
                                        color: AppTheme.primary,
                                        size: 38,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _stations.isEmpty
                                            ? 'Belum ada pos yang tersedia.'
                                            : 'Tidak ada pos ${_tabs[_type.index]} yang cocok dengan pencarian.',
                                        key: const Key('station-map-empty'),
                                        textAlign: TextAlign.center,
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton.icon(
                                        onPressed: _loadStations,
                                        icon: const Icon(Icons.refresh),
                                        label: const Text('Muat ulang'),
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
          ),
          _StationSummary(
            station: selection,
            onDetail: selection == null ? null : () => _openDetail(selection),
          ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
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
          if (index == 3) Navigator.of(context).pushNamed('/reports');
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

class _StationSummary extends StatelessWidget {
  const _StationSummary({required this.station, required this.onDetail});
  final AdminMonitoringStation? station;
  final VoidCallback? onDetail;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: const BoxDecoration(
      color: Colors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 8,
          offset: Offset(0, -2),
        ),
      ],
    ),
    child: station == null
        ? const Text(
            'Pilih marker untuk melihat ringkasan stasiun.',
            textAlign: TextAlign.center,
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${station!.name} • ${station!.area}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Chip(
                    label: Text(
                      _statusLabel(station!.status),
                      style: TextStyle(
                        color: _statusForeground(station!.status),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: _statusColor(station!.status),
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 7),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                _latestSummary(station!),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('station-map-detail'),
                  onPressed: onDetail,
                  child: const Text('Lihat Detail Lokasi'),
                ),
              ),
            ],
          ),
  );
}

String _latestSummary(AdminMonitoringStation station) {
  final values = <String>[];
  if (station.waterLevel != null) {
    values.add('Tinggi muka air: ${_number(station.waterLevel!.value)} cm');
  }
  if (station.rainfall != null) {
    values.add('Pengamatan hujan: ${_number(station.rainfall!.value)} mm');
  }
  return values.isEmpty ? 'Belum ada pengukuran.' : values.join(' • ');
}

String _number(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');

Color _statusColor(String? status) => switch (status) {
  'normal' => const Color(0xFF2E9D5B),
  'waspada' => const Color(0xFFE6B800),
  'siaga' => const Color(0xFFE96512),
  'bahaya' => const Color(0xFFD93636),
  _ => const Color(0xFF687780),
};

Color _statusForeground(String? status) =>
    status == 'waspada' ? const Color(0xFF242000) : Colors.white;

String _statusLabel(String? status) => switch (status) {
  'normal' => 'Normal',
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  _ => 'Status belum tersedia',
};
