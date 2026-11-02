import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/admin_monitoring_station.dart';
import '../models/sitaba_station.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../services/sitaba_station_api_client.dart';
import '../theme/app_theme.dart';
import '../utils/sitaba_demo_data.dart';
import '../utils/sitaba_station_presentation.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';
import 'sitaba_detail_pos_screen.dart';

enum _StationType { awlr, arr, cctv }

/// AWLR uses the same SITABA stations as Status Siaga and Detail Pos.
/// ARR/CCTV remain separate monitoring sources; they are not falsely attributed
/// to SITABA stations.
class PetaStasiunScreen extends StatefulWidget {
  const PetaStasiunScreen({
    super.key,
    this.openCctv = false,
    this.apiClient,
    this.sitabaClient,
  });

  final bool openCctv;
  final MonitoringStationApiClient? apiClient;
  final SitabaStationApiClient? sitabaClient;

  @override
  State<PetaStasiunScreen> createState() => _PetaStasiunScreenState();
}

class _PetaStasiunScreenState extends State<PetaStasiunScreen> {
  final _mapController = MapController();
  final _searchController = TextEditingController();
  late final _sitabaClient = widget.sitabaClient ?? SitabaStationApiClient();
  late final _monitoringClient =
      widget.apiClient ?? MonitoringStationApiClient();
  late _StationType _type = widget.openCctv
      ? _StationType.cctv
      : _StationType.awlr;
  SitabaStationsResponse? _sitabaResponse;
  List<AdminMonitoringStation> _monitoring = const [];
  String? _selectedKey;
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _tileError = false;

  @override
  void initState() {
    super.initState();
    _loadStations();
  }

  bool _valid(double latitude, double longitude) =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  Future<void> _loadStations() async {
    if (_type == _StationType.cctv) {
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
      if (_type == _StationType.awlr) {
        final response = await _sitabaClient.fetchStations();
        if (!mounted) return;
        setState(() {
          _sitabaResponse = response;
          _loading = false;
        });
      } else {
        final stations = await _monitoringClient.fetchStations();
        if (!mounted) return;
        setState(() {
          _monitoring = stations;
          _loading = false;
        });
      }
      _centerFirstVisible();
    } on SitabaStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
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
        _error = 'Data stasiun gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  List<SitabaStation> get _awlrMatches {
    final q = _query.trim().toLowerCase();
    return (_sitabaResponse?.stations ?? const <SitabaStation>[])
        .where((s) => _valid(s.latitude, s.longitude))
        .where(
          (s) =>
              q.isEmpty ||
              '${sitabaDisplayName(s.name)} ${sitabaDemoFor(s)?.area ?? ''} ${s.manager}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
  }

  // ARR markers are limited to the West Sumatra map area.
  // Coordinates outside this area are excluded, not silently corrected.
  bool _inWestSumatra(double lat, double lon) =>
      lat >= -3.5 && lat <= 0.8 && lon >= 98.0 && lon <= 102.5;

  List<AdminMonitoringStation> get _otherMatches {
    if (_type == _StationType.cctv) return const [];
    final q = _query.trim().toLowerCase();
    const type = 'arr';
    return _monitoring
        .where((s) => s.stationType == type)
        .where(
          (s) =>
              _valid(s.latitude, s.longitude) &&
              _inWestSumatra(s.latitude, s.longitude),
        )
        .where(
          (s) =>
              q.isEmpty ||
              '${s.name} ${s.area} ${s.streetName ?? ''}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
  }

  String _keyForSitaba(SitabaStation s) => 'sitaba-${s.id}';
  String _keyForMonitoring(AdminMonitoringStation s) => 'monitoring-${s.id}';

  SitabaStation? get _selectedAwlr {
    final rows = _awlrMatches;
    for (final s in rows) {
      if (_keyForSitaba(s) == _selectedKey) return s;
    }
    return rows.isEmpty ? null : rows.first;
  }

  AdminMonitoringStation? get _selectedOther {
    final rows = _otherMatches;
    for (final s in rows) {
      if (_keyForMonitoring(s) == _selectedKey) return s;
    }
    return rows.isEmpty ? null : rows.first;
  }

  void _centerFirstVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final latLng = _type == _StationType.awlr
          ? (_selectedAwlr == null
                ? null
                : LatLng(_selectedAwlr!.latitude, _selectedAwlr!.longitude))
          : (_selectedOther == null
                ? null
                : LatLng(_selectedOther!.latitude, _selectedOther!.longitude));
      if (latLng == null) {
        try {
          _mapController.move(const LatLng(-0.65, 100.35), 8);
        } catch (_) {}
        return;
      }
      try {
        _mapController.move(latLng, 9);
      } catch (_) {
        /* Map not attached yet. */
      }
    });
  }

  void _select(String key, LatLng point) {
    setState(() => _selectedKey = key);
    _mapController.move(
      point,
      _mapController.camera.zoom < 9 ? 10 : _mapController.camera.zoom,
    );
  }

  void _changeType(_StationType type) {
    if (_type == type) return;
    setState(() {
      _type = type;
      _selectedKey = null;
      _query = '';
      _searchController.clear();
      _error = null;
    });
    _loadStations();
  }

  void _openDetail() {
    if (_type == _StationType.awlr) {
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
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final awlr = _type == _StationType.awlr;
    final sitaba = awlr ? _selectedAwlr : null;
    final other = awlr ? null : _selectedOther;
    final count = _type == _StationType.cctv
        ? 0
        : (awlr ? _awlrMatches.length : _otherMatches.length);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('station-map-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Peta Stasiun'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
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
                      value: _StationType.cctv,
                      label: Text('CCTV'),
                    ),
                  ],
                  selected: {_type},
                  onSelectionChanged: (selection) =>
                      _changeType(selection.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('station-map-search'),
                  controller: _searchController,
                  onChanged: (text) => setState(() => _query = text),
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
                if (_query.trim().isNotEmpty && count > 0)
                  Card(
                    margin: const EdgeInsets.only(top: 6),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 150),
                      child: ListView(
                        shrinkWrap: true,
                        children: awlr
                            ? _awlrMatches
                                  .map(
                                    (s) => ListTile(
                                      dense: true,
                                      key: Key('station-search-result-${s.id}'),
                                      title: Text(sitabaDisplayName(s.name)),
                                      subtitle: Text(
                                        sitabaDemoFor(s)?.area ?? s.manager,
                                      ),
                                      onTap: () => _select(
                                        _keyForSitaba(s),
                                        LatLng(s.latitude, s.longitude),
                                      ),
                                    ),
                                  )
                                  .toList()
                            : _otherMatches
                                  .map(
                                    (s) => ListTile(
                                      dense: true,
                                      key: Key('station-search-result-${s.id}'),
                                      title: Text(s.name),
                                      subtitle: Text(s.area),
                                      onTap: () => _select(
                                        _keyForMonitoring(s),
                                        LatLng(s.latitude, s.longitude),
                                      ),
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
                    initialZoom: 8,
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
                      markers: awlr
                          ? _awlrMatches
                                .map(
                                  (s) => _marker(
                                    key: _keyForSitaba(s),
                                    point: LatLng(s.latitude, s.longitude),
                                    selected: s.id == sitaba?.id,
                                    icon: Icons.water,
                                    label: sitabaDisplayName(s.name),
                                  ),
                                )
                                .toList()
                          : _otherMatches
                                .map(
                                  (s) => _marker(
                                    key: _keyForMonitoring(s),
                                    point: LatLng(s.latitude, s.longitude),
                                    selected: s.id == other?.id,
                                    icon: _type == _StationType.cctv
                                        ? Icons.videocam_outlined
                                        : Icons.water_drop_outlined,
                                    label: s.name,
                                  ),
                                )
                                .toList(),
                    ),
                    RichAttributionWidget(
                      alignment: AttributionAlignment.bottomRight,
                      attributions: const [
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
                          'Sebagian peta gagal dimuat. Periksa koneksi internet.',
                        ),
                      ),
                    ),
                  ),
                if (_loading || _error != null || count == 0)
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
                                        color: AppTheme.primary,
                                        size: 36,
                                      ),
                                      const SizedBox(height: 8),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 300,
                                        ),
                                        child: Text(
                                          _error ??
                                              (_type == _StationType.cctv
                                                  ? 'CCTV belum tersedia. Belum ada kamera yang terhubung ke sistem.'
                                                  : 'Tidak ada pos ${_type.name.toUpperCase()} dengan koordinat Sumatera Barat yang cocok.'),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      if (_error != null)
                                        OutlinedButton(
                                          onPressed: _loadStations,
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
          ),
          if (_type != _StationType.cctv) _summary(sitaba, other),
        ],
      ),
      bottomNavigationBar: AppBottomNavigationBar(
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

  Marker _marker({
    required String key,
    required LatLng point,
    required bool selected,
    required IconData icon,
    required String label,
  }) => Marker(
    point: point,
    width: 48,
    height: 54,
    child: Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        key: Key('station-marker-$key'),
        onTap: () => _select(key, point),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: selected ? 38 : 32,
              height: selected ? 38 : 32,
              decoration: BoxDecoration(
                color: selected ? AppTheme.primary : const Color(0xFF2E9D5B),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white,
                  width: selected ? 4 : 2,
                ),
                boxShadow: const [
                  BoxShadow(color: Colors.black38, blurRadius: 5),
                ],
              ),
              child: Icon(icon, size: 18, color: Colors.white),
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

  Widget _summary(SitabaStation? sitaba, AdminMonitoringStation? other) {
    final name = sitaba == null ? other?.name : sitabaDisplayName(sitaba.name);
    final area = sitaba == null
        ? other?.area
        : (sitabaDemoFor(sitaba)?.area ?? sitaba.manager);
    final demo = sitaba == null ? null : sitabaDemoFor(sitaba);
    final info = sitaba != null
        ? (demo == null
              ? 'Belum ada nilai simulasi.'
              : 'Tinggi muka air: ${demo.cm} cm · ${demo.trend} (simulasi)')
        : other == null
        ? ''
        : (other.waterLevel != null
              ? 'Tinggi muka air: ${other.waterLevel!.value} cm'
              : other.rainfall != null
              ? 'Pengamatan hujan: ${other.rainfall!.value} mm'
              : 'Belum ada pengukuran.');
    return Container(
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
      child: name == null
          ? const Text(
              'Pilih marker untuk melihat ringkasan stasiun.',
              textAlign: TextAlign.center,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$name · $area',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                if (sitaba != null)
                  Text(
                    'Status sumber: ${sitaba.status ?? 'Belum tersedia'}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                Text(
                  info,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.textSecondary,
                  ),
                ),
                if (sitaba != null)
                  const Text(
                    'Nilai cm dan tren adalah simulasi akademik, bukan pengukuran resmi.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                if (sitaba != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('station-map-detail'),
                      onPressed: _openDetail,
                      child: const Text('Lihat Detail Lokasi'),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
