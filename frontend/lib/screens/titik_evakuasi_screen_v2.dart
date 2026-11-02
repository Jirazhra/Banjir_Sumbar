import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/evacuation_location.dart';
import '../services/evacuation_location_api_client.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';

enum _EvacuationFilter { all, points, routes, posts }

const _warningBackground = Color(0xFFFFF1C2);
const _cardBlue = Color(0xFFB7D8F7);
const _selectedBlue = Color(0xFF2186E5);

abstract interface class EvacuationOriginProvider {
  Future<LatLng> currentPosition();
}

class DeviceEvacuationOriginProvider implements EvacuationOriginProvider {
  const DeviceEvacuationOriginProvider();

  @override
  Future<LatLng> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const EvacuationLocationException(
        'Layanan lokasi tidak aktif. Pilih titik awal manual pada peta.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const EvacuationLocationException(
        'Izin lokasi ditolak. Pilih titik awal manual dengan mengetuk peta.',
      );
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return LatLng(position.latitude, position.longitude);
  }
}

class EvacuationLocationException implements Exception {
  const EvacuationLocationException(this.message);
  final String message;
}

class TitikEvakuasiScreen extends StatefulWidget {
  const TitikEvakuasiScreen({
    super.key,
    this.originProvider = const DeviceEvacuationOriginProvider(),
    this.apiClient,
    this.initialLocationId,
  });
  final EvacuationOriginProvider originProvider;
  final EvacuationLocationApiClient? apiClient;
  final String? initialLocationId;

  @override
  State<TitikEvakuasiScreen> createState() => _TitikEvakuasiScreenState();
}

class _TitikEvakuasiScreenState extends State<TitikEvakuasiScreen> {
  late final EvacuationLocationApiClient _apiClient =
      widget.apiClient ?? EvacuationLocationApiClient();
  final _mapController = MapController();
  final _searchController = TextEditingController();
  final _listController = ScrollController();
  final Map<String, GlobalKey> _cardKeys = {};
  _EvacuationFilter _filter = _EvacuationFilter.all;
  String _query = '';
  String? _selectedId;
  LatLng? _origin;
  bool _originIsDevice = false;
  bool _gettingLocation = false;
  bool _tileError = false;
  bool _mapReady = false;
  bool _mapLoading = true;
  bool _loadingLocations = true;
  String? _loadError;
  List<EvacuationLocation> _locations = const [];
  Timer? _mapLoadingTimer;

  @override
  void initState() {
    super.initState();
    _loadLocations();
    _mapLoadingTimer = Timer(const Duration(seconds: 8), () {
      if (mounted && _mapLoading) setState(() => _mapLoading = false);
    });
  }

  Future<void> _loadLocations() async {
    setState(() {
      _loadingLocations = true;
      _loadError = null;
    });
    try {
      final locations = await _apiClient.fetchLocations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
        _loadingLocations = false;
        final initial = widget.initialLocationId;
        if (initial != null && locations.any((item) => item.id == initial)) {
          _selectedId = initial;
        } else if (!_filtered.any((item) => item.id == _selectedId)) {
          _selectedId = null;
        }
      });
      final initialLocation = widget.initialLocationId == null
          ? null
          : locations
                .where((item) => item.id == widget.initialLocationId)
                .firstOrNull;
      if (initialLocation != null) _select(initialLocation, scrollToCard: true);
    } on EvacuationLocationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.message;
        _loadingLocations = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Lokasi evakuasi gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loadingLocations = false;
      });
    }
  }

  List<EvacuationLocation> get _filtered {
    final query = _query.trim().toLowerCase();
    final rows = _locations.where((location) {
      final categoryMatches = switch (_filter) {
        _EvacuationFilter.all => true,
        _EvacuationFilter.points =>
          location.category == EvacuationCategory.evacuationPoint,
        // Jalur adalah mode navigasi menuju titik evakuasi, bukan
        // kategori tersendiri pada tabel evacuation_locations.
        _EvacuationFilter.routes =>
          location.category == EvacuationCategory.evacuationPoint,
        _EvacuationFilter.posts => location.category == EvacuationCategory.post,
      };
      final queryMatches =
          query.isEmpty ||
          '${location.name} ${location.area}'.toLowerCase().contains(query);
      return categoryMatches && queryMatches;
    }).toList();
    if (_origin != null) {
      const distance = Distance();
      rows.sort(
        (a, b) => distance
            .as(LengthUnit.Meter, _origin!, a.point)
            .compareTo(distance.as(LengthUnit.Meter, _origin!, b.point)),
      );
    }
    return rows;
  }

  void _select(EvacuationLocation location, {bool scrollToCard = false}) {
    setState(() => _selectedId = location.id);
    if (_mapReady) _mapController.move(location.point, 11);
    if (scrollToCard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = _cardKeys[location.id]?.currentContext;
        if (context != null) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 300),
            alignment: .15,
          );
        }
      });
    }
  }

  void _setFilter(_EvacuationFilter filter) {
    setState(() {
      _filter = filter;
      if (!_filtered.any((item) => item.id == _selectedId)) _selectedId = null;
    });
  }

  Future<void> _useDeviceLocation() async {
    setState(() => _gettingLocation = true);
    try {
      final point = await widget.originProvider.currentPosition();
      if (!mounted) return;
      setState(() {
        _origin = point;
        _originIsDevice = true;
        _gettingLocation = false;
      });
      if (_mapReady) _mapController.move(point, 10);
      _showMessage(
        'Titik awal perangkat tersedia. Jarak pada daftar adalah jarak garis lurus.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _gettingLocation = false);
      final message = error is EvacuationLocationException
          ? error.message
          : 'Lokasi tidak tersedia. Pilih titik awal manual dengan mengetuk peta.';
      _showMessage(message);
    }
  }

  Future<void> _openRoute(EvacuationLocation destination) async {
    final params = <String, String>{
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'driving',
    };
    // Tanpa titik awal, Google Maps menentukan lokasi perangkat sendiri.
    // Titik awal manual dikirim eksplisit agar rute sesuai pilihan pengguna.
    if (_origin != null) {
      params['origin'] = '${_origin!.latitude},${_origin!.longitude}';
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showMessage('Google Maps tidak dapat dibuka. Coba lagi.');
      }
    } catch (_) {
      if (mounted) _showMessage('Google Maps tidak dapat dibuka. Coba lagi.');
    }
  }

  void _setManualOrigin(LatLng point) {
    setState(() {
      _origin = point;
      _originIsDevice = false;
    });
    _showMessage(
      'Titik awal manual dipilih. Jarak yang ditampilkan adalah jarak garis lurus.',
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  void dispose() {
    _mapController.dispose();
    _mapLoadingTimer?.cancel();
    _searchController.dispose();
    _listController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final locations = _filtered;
    final selected = locations
        .where((location) => location.id == _selectedId)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('evacuation-back'),
          tooltip: 'Kembali ke beranda',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Titik Evakuasi'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('evacuation-settings'),
            tooltip: 'Pengaturan',
            onPressed: () => SettingsNavigation.open(context),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: const Key('evacuation-list'),
            controller: _listController,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
            children: [
              const SizedBox(height: 2),
              _FilterBar(value: _filter, onChanged: _setFilter),
              const SizedBox(height: 12),
              TextField(
                key: const Key('evacuation-search'),
                controller: _searchController,
                onChanged: (value) => setState(() {
                  _query = value;
                  if (!_filtered.any((item) => item.id == _selectedId)) {
                    _selectedId = null;
                  }
                }),
                decoration: InputDecoration(
                  hintText: 'Cari lokasi atau wilayah',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _searchController.clear();
                            setState(() {
                              _query = '';
                              _selectedId = null;
                            });
                          },
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: const BorderSide(color: Color(0xFFD2DAE2)),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _buildMap(locations, selected),
              if (_filter == _EvacuationFilter.routes) ...[
                const SizedBox(height: 10),
                const Text(
                  'Pilih titik evakuasi pada peta atau daftar, kemudian buka '
                  'petunjuk arah di Google Maps. Rute belum diverifikasi aman '
                  'dari banjir.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
                if (selected != null) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('evacuation-open-route'),
                      onPressed: () => _openRoute(selected),
                      icon: const Icon(Icons.directions),
                      label: Text('Buka rute ke ${selected.name}'),
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('evacuation-use-location'),
                onPressed: _gettingLocation ? null : _useDeviceLocation,
                icon: _gettingLocation
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: Text(
                  _gettingLocation ? 'Mencari lokasi…' : 'Gunakan Lokasi Saya',
                ),
              ),
              if (_origin != null) ...[
                const SizedBox(height: 8),
                Text(
                  _originIsDevice
                      ? 'Titik awal: lokasi perangkat'
                      : 'Titik awal: dipilih manual pada peta',
                  key: const Key('evacuation-origin-label'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Text(
                  'Urutan terdekat berdasarkan jarak garis lurus, bukan rute perjalanan.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ] else ...[
                const SizedBox(height: 8),
                const Text(
                  'Ketuk peta untuk memilih titik awal manual. Sebelum titik awal dipilih, daftar tidak diurutkan berdasarkan kedekatan.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppTheme.textSecondary,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Text(
                _origin == null
                    ? 'Lokasi'
                    : 'Urutan terdekat • jarak garis lurus',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Lokasi demo akademik dari database admin, belum diverifikasi sebagai tempat evakuasi resmi. Petunjuk arah bukan jaminan rute aman dari banjir.',
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 10),
              if (_loadingLocations)
                const Card(
                  key: Key('evacuation-loading'),
                  child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Row(
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(width: 14),
                        Expanded(child: Text('Memuat lokasi evakuasi…')),
                      ],
                    ),
                  ),
                )
              else if (_loadError != null)
                Card(
                  key: const Key('evacuation-error'),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        Text(_loadError!, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          key: const Key('evacuation-retry'),
                          onPressed: _loadLocations,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (locations.isEmpty)
                _EmptyResults(
                  filter: _filter,
                  query: _query,
                  hasLocations: _locations.isNotEmpty,
                )
              else
                ...locations.map((location) {
                  final key = _cardKeys.putIfAbsent(location.id, GlobalKey.new);
                  return _LocationCard(
                    key: key,
                    location: location,
                    selected: location.id == selected?.id,
                    distanceKm: _origin == null
                        ? null
                        : const Distance().as(
                            LengthUnit.Kilometer,
                            _origin!,
                            location.point,
                          ),
                    onSelect: () => _select(location),
                    onRoute: _filter == _EvacuationFilter.routes
                        ? () => _openRoute(location)
                        : null,
                    onDetail: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => EvacuationDetailScreen(
                          locationId: location.id,
                          apiClient: _apiClient,
                          initialLocation: location,
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _EvacuationBottomNav(
        onHome: () => Navigator.of(context).popUntil((route) => route.isFirst),
        onRain: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
        ),
        onDonation: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const DonationScreen())),
        onReports: () => Navigator.of(context).pushNamed('/reports'),
      ),
    );
  }

  Widget _buildMap(
    List<EvacuationLocation> locations,
    EvacuationLocation? selected,
  ) => ClipRRect(
    borderRadius: BorderRadius.circular(24),
    child: SizedBox(
      height: 310,
      child: Stack(
        children: [
          FlutterMap(
            key: const Key('evacuation-map'),
            mapController: _mapController,
            options: MapOptions(
              initialCenter: const LatLng(-0.7, 100.35),
              initialZoom: 7.1,
              minZoom: 5,
              maxZoom: 18,
              onMapReady: () => setState(() => _mapReady = true),
              onTap: (_, point) => _setManualOrigin(point),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.example.banjir_sumbar',
                maxNativeZoom: 19,
                errorTileCallback: (tile, error, stackTrace) {
                  if (mounted && !_tileError) {
                    setState(() {
                      _tileError = true;
                      _mapLoading = false;
                    });
                  }
                },
              ),
              MarkerLayer(
                markers: [
                  ...locations.map((location) {
                    final isSelected = location.id == selected?.id;
                    return Marker(
                      point: location.point,
                      width: 48,
                      height: 54,
                      child: Semantics(
                        button: true,
                        label:
                            '${_displayLocationName(location.name)}, ${location.area}',
                        child: GestureDetector(
                          key: Key('evacuation-marker-${location.id}'),
                          onTap: () => _select(location, scrollToCard: true),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: isSelected ? 38 : 32,
                                height: isSelected ? 38 : 32,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? _selectedBlue
                                      : Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.white
                                        : AppTheme.primary,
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
                                  _categoryIcon(location.category),
                                  color: isSelected
                                      ? Colors.white
                                      : AppTheme.primary,
                                  size: 20,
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
                  }),
                  if (_origin != null)
                    Marker(
                      point: _origin!,
                      width: 40,
                      height: 45,
                      child: const Icon(
                        Icons.my_location,
                        color: Color(0xFFD32F2F),
                        size: 34,
                      ),
                    ),
                ],
              ),
              RichAttributionWidget(
                alignment: AttributionAlignment.bottomRight,
                showFlutterMapAttribution: false,
                attributions: [
                  TextSourceAttribution('© OpenStreetMap contributors'),
                ],
              ),
            ],
          ),
          Positioned(
            left: 10,
            top: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .93),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                child: Text(
                  'Lokasi simulasi • dari server',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          if (_mapLoading && !_tileError)
            const Positioned(
              left: 10,
              right: 10,
              bottom: 32,
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(9),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox.square(
                        dimension: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      SizedBox(width: 9),
                      Text('Memuat peta…'),
                    ],
                  ),
                ),
              ),
            ),
          if (_loadingLocations)
            const Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text('Memuat lokasi…'),
                ),
              ),
            ),
          if (_loadError != null)
            const Center(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Lokasi belum dapat dimuat. Coba lagi dari daftar.',
                  ),
                ),
              ),
            ),
          if (!_loadingLocations && _loadError == null && locations.isEmpty)
            Center(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(_emptyMapMessage()),
                ),
              ),
            ),
          if (_tileError)
            Positioned(
              left: 10,
              right: 10,
              bottom: 32,
              child: Material(
                color: _warningBackground,
                borderRadius: BorderRadius.circular(10),
                child: const Padding(
                  padding: EdgeInsets.all(9),
                  child: Text(
                    'Peta gagal dimuat. Periksa koneksi internet; daftar lokasi tetap tersedia.',
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  String _emptyMapMessage() {
    if (_locations.isEmpty && _query.isEmpty) {
      return 'Belum ada lokasi evakuasi tersedia.';
    }
    return 'Tidak ada lokasi yang cocok.';
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.value, required this.onChanged});
  final _EvacuationFilter value;
  final ValueChanged<_EvacuationFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    const options = [
      (_EvacuationFilter.all, 'Semua'),
      (_EvacuationFilter.points, 'Titik Evakuasi'),
      (_EvacuationFilter.routes, 'Jalur Evakuasi'),
      (_EvacuationFilter.posts, 'Posko'),
    ];
    return Row(
      key: const Key('evacuation-filter'),
      children: [
        for (final option in options)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Semantics(
                button: true,
                selected: value == option.$1,
                label: option.$2,
                child: Material(
                  color: value == option.$1
                      ? AppTheme.primary
                      : const Color(0xFFB9D2EC),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    key: Key('evacuation-filter-${option.$1.name}'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => onChanged(option.$1),
                    child: SizedBox(
                      height: 46,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              option.$2,
                              maxLines: 1,
                              style: TextStyle(
                                color: value == option.$1
                                    ? Colors.white
                                    : AppTheme.textPrimary,
                                fontSize: 13,
                                fontWeight: value == option.$1
                                    ? FontWeight.w700
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyResults extends StatelessWidget {
  const _EmptyResults({
    required this.filter,
    required this.query,
    required this.hasLocations,
  });
  final _EvacuationFilter filter;
  final String query;
  final bool hasLocations;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Text(
        !hasLocations && query.isEmpty
            ? 'Belum ada lokasi evakuasi yang tersedia.'
            : 'Tidak ada lokasi evakuasi yang cocok dengan filter atau pencarian.',
      ),
    ),
  );
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    super.key,
    required this.location,
    required this.selected,
    required this.distanceKm,
    required this.onSelect,
    required this.onDetail,
    this.onRoute,
  });
  final EvacuationLocation location;
  final bool selected;
  final double? distanceKm;
  final VoidCallback onSelect;
  final VoidCallback onDetail;
  final VoidCallback? onRoute;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : AppTheme.textPrimary;
    return Card(
      key: Key('evacuation-card-${location.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: selected ? 4 : 2,
      color: selected ? _selectedBlue : _cardBlue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8, right: 12),
                child: Icon(
                  _categoryIcon(location.category),
                  size: 42,
                  color: foreground,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayLocationName(location.name),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                    Text(
                      '${_categoryName(location.category)} • ${location.area}',
                      style: TextStyle(
                        color: foreground.withValues(alpha: .85),
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: foreground,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            distanceKm == null
                                ? 'Jarak belum dihitung'
                                : '${distanceKm!.toStringAsFixed(1)} km • Jarak garis lurus',
                            style: TextStyle(
                              color: foreground,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (distanceKm != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Estimasi perjalanan belum tersedia',
                          style: TextStyle(
                            color: foreground.withValues(alpha: .85),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    if (onRoute != null) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: onRoute,
                          icon: const Icon(Icons.directions),
                          label: const Text('Buka Jalur Google Maps'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: Key('evacuation-detail-${location.id}'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFFC928),
                          foregroundColor: Colors.black87,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          minimumSize: const Size(0, 40),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        onPressed: onDetail,
                        child: const Text(
                          'Lihat Detail Lengkapnya',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EvacuationDetailScreen extends StatefulWidget {
  const EvacuationDetailScreen({
    super.key,
    required this.locationId,
    required this.apiClient,
    this.initialLocation,
  });
  final EvacuationLocation? initialLocation;
  final String locationId;
  final EvacuationLocationApiClient apiClient;

  @override
  State<EvacuationDetailScreen> createState() => _EvacuationDetailScreenState();
}

class _EvacuationDetailScreenState extends State<EvacuationDetailScreen> {
  EvacuationLocation? _location;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    // Data daftar sudah berasal dari API. Gunakan sebagai detail awal agar
    // ID demo yang ditolak endpoint detail tidak menghalangi tampilan.
    _location = widget.initialLocation;
    _loading = _location == null;
    if (_location == null) _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _loading = _location == null;
      _error = null;
    });
    try {
      final location = await widget.apiClient.fetchLocationDetail(
        widget.locationId,
      );
      if (!mounted) return;
      setState(() {
        _location = location;
        _loading = false;
      });
    } on EvacuationLocationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _location == null ? error.message : null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = _location == null
            ? 'Detail lokasi evakuasi gagal dimuat. Coba lagi.'
            : null;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final location = _location;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('evacuation-detail-back'),
          tooltip: 'Kembali ke daftar',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Detail Evakuasi'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('evacuation-detail-settings'),
            tooltip: 'Pengaturan',
            onPressed: () => SettingsNavigation.open(context),
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                key: Key('evacuation-detail-loading'),
              ),
            )
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      key: const Key('evacuation-detail-error'),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('evacuation-detail-retry'),
                      onPressed: _loadDetail,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : location == null
          ? const Center(child: Text('Lokasi evakuasi tidak ditemukan.'))
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 700),
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    Card(
                      color: _cardBlue,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              _categoryIcon(location.category),
                              size: 42,
                              color: AppTheme.primary,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _displayLocationName(location.name),
                              key: const Key('evacuation-detail-title'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _categoryName(location.category),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(location.area),
                            if (location.subdistrict?.isNotEmpty == true)
                              Text(location.subdistrict!),
                            const SizedBox(height: 8),
                            Text(
                              location.operationalStatus ??
                                  'Status operasional belum tersedia',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _InfoTile(
                      icon: Icons.place_outlined,
                      label: 'Alamat',
                      value: location.address ?? 'Belum tersedia',
                    ),
                    _InfoTile(
                      icon: Icons.location_city_outlined,
                      label: 'Kota/Kabupaten',
                      value: location.area,
                    ),
                    _InfoTile(
                      icon: Icons.my_location,
                      label: 'Koordinat',
                      value:
                          '${location.latitude.toStringAsFixed(6)}, ${location.longitude.toStringAsFixed(6)}',
                    ),
                    _InfoTile(
                      icon: Icons.home_work_outlined,
                      label: 'Fasilitas',
                      value:
                          location.facilities == null ||
                              location.facilities!.isEmpty
                          ? 'Belum tersedia'
                          : location.facilities!.join(', '),
                    ),
                    _InfoTile(
                      icon: Icons.people_outline,
                      label: 'Kapasitas',
                      value: location.capacity?.toString() ?? 'Belum tersedia',
                    ),
                    _InfoTile(
                      icon: Icons.access_time,
                      label: 'Jam operasional',
                      value: location.operatingHours ?? 'Belum tersedia',
                    ),
                    _InfoTile(
                      icon: Icons.phone_outlined,
                      label: 'Kontak',
                      value: location.contact ?? 'Belum tersedia',
                      onTap: _phoneAction(context, location.contact),
                    ),
                    _InfoTile(
                      icon: Icons.source_outlined,
                      label: 'Sumber informasi',
                      value: location.source ?? 'Belum tersedia',
                    ),
                    _InfoTile(
                      icon: Icons.update,
                      label: 'Diperbarui',
                      value: location.updatedAt ?? 'Belum tersedia',
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key('evacuation-directions'),
                      onPressed: () => _openDirections(context, location),
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text('Petunjuk Arah'),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Lokasi ini adalah data simulasi akademik, bukan pos evakuasi resmi. Petunjuk arah membuka Google Maps; rute belum diverifikasi aman dari banjir.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  VoidCallback? _phoneAction(BuildContext context, String? phone) {
    final number = phone?.trim();
    if (number == null || number.isEmpty) return null;
    return () async {
      final uri = Uri(scheme: 'tel', path: number);
      try {
        if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
            context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Aplikasi telepon tidak dapat dibuka.'),
            ),
          );
        }
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Aplikasi telepon tidak dapat dibuka.'),
            ),
          );
        }
      }
    };
  }

  Future<void> _openDirections(
    BuildContext context,
    EvacuationLocation location,
  ) async {
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${location.latitude},${location.longitude}',
    });
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
          context.mounted) {
        _showLaunchError(context);
      }
    } catch (_) {
      if (context.mounted) _showLaunchError(context);
    }
  }

  void _showLaunchError(BuildContext context) => ScaffoldMessenger.of(context)
      .showSnackBar(
        const SnackBar(
          content: Text(
            'Layanan peta tidak dapat dibuka. Periksa koordinat tujuan dan coba lagi.',
          ),
        ),
      );
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    this.onTap,
  });
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppTheme.primary),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value),
    ),
  );
}

class _EvacuationBottomNav extends StatelessWidget {
  const _EvacuationBottomNav({
    required this.onHome,
    required this.onRain,
    required this.onDonation,
    required this.onReports,
  });
  final VoidCallback onHome, onRain, onDonation, onReports;
  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    currentIndex: 0,
    type: BottomNavigationBarType.fixed,
    selectedItemColor: AppTheme.primary,
    unselectedItemColor: AppTheme.textPrimary,
    onTap: (index) => [onHome, onRain, onDonation, onReports][index](),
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
  );
}

IconData _categoryIcon(EvacuationCategory category) => switch (category) {
  EvacuationCategory.evacuationPoint => Icons.place_outlined,
  EvacuationCategory.evacuationRoute => Icons.route_outlined,
  EvacuationCategory.post => Icons.home_work_outlined,
};
String _categoryName(EvacuationCategory category) => switch (category) {
  EvacuationCategory.evacuationPoint => 'Titik Evakuasi',
  EvacuationCategory.evacuationRoute => 'Jalur Evakuasi',
  EvacuationCategory.post => 'Posko',
};

// Nama singkat untuk presentasi; status simulasi tetap dijelaskan pada UI.
String _displayLocationName(String name) =>
    name.replaceFirst(RegExp(r'^Demo\s+', caseSensitive: false), '');
