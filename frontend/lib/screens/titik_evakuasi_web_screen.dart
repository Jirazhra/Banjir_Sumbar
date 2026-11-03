part of 'home_web_screen.dart';

enum _WebEvacuationFilter { all, points, routes, nearestPosts }

class TitikEvakuasiWebScreen extends StatefulWidget {
  const TitikEvakuasiWebScreen({
    super.key,
    this.apiClient,
    this.originProvider = const DeviceEvacuationOriginProvider(),
    this.onNavigate,
  });

  final EvacuationLocationApiClient? apiClient;
  final EvacuationOriginProvider originProvider;
  final ValueChanged<String>? onNavigate;

  @override
  State<TitikEvakuasiWebScreen> createState() => _TitikEvakuasiWebScreenState();
}

class _TitikEvakuasiWebScreenState extends State<TitikEvakuasiWebScreen> {
  static const _panelBlue = Color(0xFFBCD7F2);
  static const _lineBlue = Color(0xFF91AFCB);
  static const _selectedBlue = Color(0xFF2186E5);

  late final EvacuationLocationApiClient _client =
      widget.apiClient ?? EvacuationLocationApiClient();
  final _headerSearch = TextEditingController();
  final _locationSearch = TextEditingController();
  final _mapController = MapController();

  List<EvacuationLocation> _locations = const [];
  _WebEvacuationFilter _filter = _WebEvacuationFilter.all;
  String _query = '';
  String? _selectedId;
  LatLng? _origin;
  String? _originError;
  String? _loadError;
  bool _loading = true;
  bool _gettingLocation = false;
  bool _mapReady = false;
  bool _tileError = false;

  static const _destinations = _HomeWebScreenState._navigation;

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  @override
  void dispose() {
    _headerSearch.dispose();
    _locationSearch.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final rows = await _client.fetchLocations();
      if (!mounted) return;
      setState(() {
        _locations = rows.where((location) => location.isActive).toList();
        _loading = false;
        if (!_visible.any((location) => location.id == _selectedId)) {
          _selectedId = null;
        }
      });
    } on EvacuationLocationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loadError =
            'Lokasi evakuasi gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  List<EvacuationLocation> get _visible {
    final needle = _query.trim().toLowerCase();
    final rows = _locations.where((location) {
      final categoryMatches = switch (_filter) {
        _WebEvacuationFilter.all => true,
        _WebEvacuationFilter.points =>
          location.category == EvacuationCategory.evacuationPoint,
        // Data rute saat ini tidak memiliki geometri tersendiri. Ikuti fungsi
        // lama dengan menampilkan tujuan titik evakuasi pada mode jalur.
        _WebEvacuationFilter.routes =>
          location.category == EvacuationCategory.evacuationPoint,
        _WebEvacuationFilter.nearestPosts =>
          location.category == EvacuationCategory.post,
      };
      final textMatches =
          needle.isEmpty ||
          '${location.name} ${location.area} ${location.subdistrict ?? ''} ${location.address ?? ''}'
              .toLowerCase()
              .contains(needle);
      return categoryMatches && textMatches;
    }).toList();
    final origin = _origin;
    if (origin != null) {
      rows.sort(
        (a, b) => const Distance()
            .as(LengthUnit.Meter, origin, a.point)
            .compareTo(const Distance().as(LengthUnit.Meter, origin, b.point)),
      );
    }
    return rows;
  }

  EvacuationLocation? get _selected {
    for (final location in _visible) {
      if (location.id == _selectedId) return location;
    }
    return null;
  }

  void _select(EvacuationLocation location) {
    setState(() => _selectedId = location.id);
    if (_mapReady) _mapController.move(location.point, 11);
  }

  void _setFilter(_WebEvacuationFilter filter) {
    setState(() {
      _filter = filter;
      if (!_visible.any((location) => location.id == _selectedId)) {
        _selectedId = null;
      }
    });
    if (filter == _WebEvacuationFilter.nearestPosts && _origin == null) {
      _useDeviceLocation();
    }
  }

  Future<void> _useDeviceLocation() async {
    if (_gettingLocation) return;
    setState(() {
      _gettingLocation = true;
      _originError = null;
    });
    try {
      final point = await widget.originProvider.currentPosition();
      if (!mounted) return;
      setState(() {
        _origin = point;
        _gettingLocation = false;
        _originError = null;
      });
      if (_mapReady) _mapController.move(point, 10);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _gettingLocation = false;
        _originError = error is EvacuationLocationException ? error.message : 'Lokasi tidak tersedia. Izin mungkin ditolak atau layanan lokasi tidak aktif.';
      });
    }
  }

  void _setManualOrigin(LatLng point) {
    setState(() {
      _origin = point;
      _originError = null;
    });
    if (_filter == _WebEvacuationFilter.nearestPosts) {
      setState(() {
        if (!_visible.any((location) => location.id == _selectedId)) {
          _selectedId = null;
        }
      });
    }
  }

  double? _distanceKm(EvacuationLocation location) {
    final origin = _origin;
    if (origin == null) return null;
    return const Distance().as(LengthUnit.Kilometer, origin, location.point);
  }

  Future<void> _openDirections(EvacuationLocation destination) async {
    final params = <String, String>{
      'api': '1',
      'destination': '${destination.latitude},${destination.longitude}',
      'travelmode': 'driving',
    };
    if (_origin case final origin?) {
      params['origin'] = '${origin.latitude},${origin.longitude}';
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', params);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _showMessage('Google Maps tidak dapat dibuka. Coba lagi.');
      }
    } on Object {
      if (mounted) _showMessage('Google Maps tidak dapat dibuka. Coba lagi.');
    }
  }

  void _openDetail(EvacuationLocation location) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EvacuationDetailScreen(
          locationId: location.id,
          initialLocation: location,
          apiClient: _client,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final destination in _destinations)
              ListTile(
                leading: Icon(destination.icon),
                title: Text(destination.title),
                selected: destination.title == 'Titik Evakuasi',
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (destination.title != 'Titik Evakuasi') {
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
    key: const Key('evacuation-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'evacuation-web',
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
                        destinations: _destinations,
                        selectedTitle: 'Titik Evakuasi',
                        keyPrefix: 'evacuation-web',
                        onSelect: (title) {
                          if (title != 'Titik Evakuasi') {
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
                          hintText: 'Cari titik evakuasi atau posko',
                          keyPrefix: 'evacuation-web',
                          onSearch: (value) {
                            _locationSearch.text = value;
                            setState(() => _query = value);
                          },
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('evacuation-web-scroll'),
                            child: Column(
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 30 : 16,
                                    18,
                                    wide ? 30 : 16,
                                    24,
                                  ),
                                  child: _content(constraints.maxWidth),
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

  Widget _content(double screenWidth) {
    final locations = _visible;
    final selected = _selected;
    final desktopLayout = screenWidth >= 1120;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Titik Evakuasi',
          style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 18),
        _filterBar(),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 850;
            final search = TextField(
              key: const Key('evacuation-web-search'),
              controller: _locationSearch,
              onChanged: (value) => setState(() {
                _query = value;
                if (!_visible.any((item) => item.id == _selectedId)) {
                  _selectedId = null;
                }
              }),
              decoration: InputDecoration(
                hintText: 'Cari lokasi, wilayah, atau alamat',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _locationSearch.clear();
                          _headerSearch.clear();
                          setState(() {
                            _query = '';
                            _selectedId = null;
                          });
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            );
            final locationButton = OutlinedButton.icon(
              key: const Key('evacuation-web-use-location'),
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
            );
            if (!horizontal) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [search, const SizedBox(height: 10), locationButton],
              );
            }
            return Row(
              children: [
                Expanded(flex: 7, child: search),
                const SizedBox(width: 14),
                locationButton,
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        Text(
          _origin == null
              ? 'Lokasi belum dipilih. Jarak dan urutan terdekat belum tersedia.'
              : 'Jarak yang ditampilkan adalah jarak garis lurus, bukan jarak atau waktu tempuh rute.',
          key: const Key('evacuation-web-distance-note'),
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13),
        ),
        if (_originError != null) ...[
          const SizedBox(height: 10),
          _messagePanel(
            key: const Key('evacuation-web-location-denied'),
            icon: Icons.location_off_outlined,
            text: _originError!,
            action: TextButton.icon(
              onPressed: _useDeviceLocation,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ),
        ],
        if (_filter == _WebEvacuationFilter.routes) ...[
          const SizedBox(height: 10),
          const Text(
            'Pilih titik pada peta atau daftar untuk membuka petunjuk arah. Data rute belum tersedia; rute Google Maps belum diverifikasi aman dari banjir.',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13),
          ),
        ],
        const SizedBox(height: 16),
        if (_loading)
          _messagePanel(
            key: const Key('evacuation-web-loading'),
            icon: Icons.hourglass_top,
            text: 'Memuat lokasi evakuasi…',
            action: const CircularProgressIndicator(),
          )
        else if (_loadError != null)
          _messagePanel(
            key: const Key('evacuation-web-error'),
            icon: Icons.cloud_off_outlined,
            text: _loadError!,
            action: FilledButton.icon(
              key: const Key('evacuation-web-retry'),
              onPressed: _loadLocations,
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          )
        else if (locations.isEmpty)
          _messagePanel(
            key: const Key('evacuation-web-empty'),
            icon: Icons.location_off_outlined,
            text: _emptyMessage(),
          )
        else
          LayoutBuilder(
            builder: (context, bodyConstraints) {
              final sideBySide =
                  desktopLayout && bodyConstraints.maxWidth >= 850;
              final map = _mapPanel(locations, selected, sideBySide);
              final list = _locationList(locations, selected);
              if (!sideBySide) {
                return Column(
                  children: [map, const SizedBox(height: 16), list],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: map),
                  const SizedBox(width: 22),
                  Expanded(flex: 5, child: list),
                ],
              );
            },
          ),
        const SizedBox(height: 16),
        const Text(
          'Petunjuk arah membuka layanan peta eksternal. Keamanan rute saat banjir belum diverifikasi.',
          style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _filterBar() {
    const options = <(_WebEvacuationFilter, String)>[
      (_WebEvacuationFilter.all, 'Semua'),
      (_WebEvacuationFilter.points, 'Titik Evakuasi'),
      (_WebEvacuationFilter.routes, 'Jalur Evakuasi'),
      (_WebEvacuationFilter.nearestPosts, 'Posko Terdekat'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        key: const Key('evacuation-web-filter'),
        children: [
          for (final option in options)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('evacuation-web-filter-${option.$1.name}'),
                label: Text(option.$2),
                selected: _filter == option.$1,
                onSelected: (_) => _setFilter(option.$1),
                selectedColor: AppTheme.primary,
                backgroundColor: const Color(0xFFE4F0FA),
                labelStyle: TextStyle(
                  color: _filter == option.$1 ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _mapPanel(
    List<EvacuationLocation> locations,
    EvacuationLocation? selected,
    bool wide,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          key: const Key('evacuation-web-map-container'),
          height: wide ? 680 : 420,
          child: Stack(
            children: [
              FlutterMap(
                key: const Key('evacuation-web-map'),
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: const LatLng(-0.7, 100.35),
                  initialZoom: 7,
                  minZoom: 5,
                  maxZoom: 18,
                  onMapReady: () => setState(() => _mapReady = true),
                  onTap: (_, point) => _setManualOrigin(point),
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
                    markers: [
                      ...locations.map((location) {
                        final isSelected = location.id == selected?.id;
                        return Marker(
                          point: location.point,
                          width: 48,
                          height: 54,
                          child: Semantics(
                            button: true,
                            label: '${location.name}, ${location.area}',
                            child: GestureDetector(
                              key: Key('evacuation-web-marker-${location.id}'),
                              onTap: () => _select(location),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: isSelected ? 40 : 34,
                                    height: isSelected ? 40 : 34,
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
                                      _webEvacuationIcon(location.category),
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
                      if (_origin case final origin?)
                        Marker(
                          key: const Key('evacuation-web-origin-marker'),
                          point: origin,
                          width: 40,
                          height: 44,
                          child: const Icon(
                            Icons.my_location,
                            color: Color(0xFFD32F2F),
                            size: 34,
                          ),
                        ),
                    ],
                  ),
                  const RichAttributionWidget(
                    alignment: AttributionAlignment.bottomRight,
                    showFlutterMapAttribution: false,
                    attributions: [
                      TextSourceAttribution('© OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
              if (_tileError)
                Positioned(
                  left: 10,
                  right: 10,
                  top: 10,
                  child: Material(
                    color: const Color(0xFFFFF1C2),
                    borderRadius: BorderRadius.circular(10),
                    child: const Padding(
                      padding: EdgeInsets.all(10),
                      child: Text(
                        'Peta dasar gagal dimuat. Daftar lokasi tetap tersedia.',
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 10,
                bottom: 10,
                child: Material(
                  color: Colors.white.withValues(alpha: .94),
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    child: Text(
                      'Ketuk peta untuk menetapkan titik awal manual.',
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'Jarak dihitung sebagai garis lurus dari titik awal, bukan jarak perjalanan.',
        style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
      ),
    ],
  );

  Widget _locationList(
    List<EvacuationLocation> locations,
    EvacuationLocation? selected,
  ) => Column(
    key: const Key('evacuation-web-list'),
    children: [
      if (_filter == _WebEvacuationFilter.nearestPosts && _origin == null)
        _messagePanel(
          key: const Key('evacuation-web-no-origin'),
          icon: Icons.info_outline,
          text: 'Lokasi awal belum tersedia. Posko di bawah belum diurutkan berdasarkan jarak.',
          action: TextButton.icon(
            onPressed: _gettingLocation ? null : _useDeviceLocation,
            icon: const Icon(Icons.my_location),
            label: const Text('Gunakan lokasi'),
          ),
        ),
      for (final location in locations)
        _EvacuationWebCard(
          key: Key('evacuation-web-card-${location.id}'),
          location: location,
          selected: selected?.id == location.id,
          distanceKm: _distanceKm(location),
          showRoute: _filter == _WebEvacuationFilter.routes,
          onSelect: () => _select(location),
          onDetail: () => _openDetail(location),
          onDirections: () => _openDirections(location),
        ),
    ],
  );

  String _emptyMessage() {
    if (_locations.isEmpty) return 'Belum ada lokasi evakuasi tersedia.';
    if (_filter == _WebEvacuationFilter.routes) {
      return 'Data jalur terpisah belum tersedia. Pilih titik evakuasi sebagai tujuan arah.';
    }
    if (_filter == _WebEvacuationFilter.nearestPosts && _origin == null) {
      return 'Belum ada posko yang cocok. Lokasi perangkat tidak diminta otomatis.';
    }
    return 'Tidak ada lokasi yang cocok dengan pencarian atau filter.';
  }

  Widget _messagePanel({
    required Key key,
    required IconData icon,
    required String text,
    Widget? action,
  }) => Container(
    key: key,
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: _panelBlue,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _lineBlue),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
        ?action,
      ],
    ),
  );
}

class _EvacuationWebCard extends StatelessWidget {
  const _EvacuationWebCard({
    super.key,
    required this.location,
    required this.selected,
    required this.distanceKm,
    required this.showRoute,
    required this.onSelect,
    required this.onDetail,
    required this.onDirections,
  });

  final EvacuationLocation location;
  final bool selected;
  final double? distanceKm;
  final bool showRoute;
  final VoidCallback onSelect;
  final VoidCallback onDetail;
  final VoidCallback onDirections;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? Colors.white : Colors.black87;
    return Card(
      key: Key('evacuation-web-location-${location.id}'),
      margin: const EdgeInsets.only(bottom: 12),
      color: selected ? const Color(0xFF2186E5) : const Color(0xFFBCD7F2),
      elevation: selected ? 4 : 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    _webEvacuationIcon(location.category),
                    size: 38,
                    color: foreground,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          location.name,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: foreground,
                          ),
                        ),
                        Text(
                          '${_webEvacuationCategory(location.category)} · ${location.area}',
                          style: TextStyle(
                            color: foreground.withValues(alpha: .82),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(Icons.location_on, color: Colors.white),
                ],
              ),
              const SizedBox(height: 10),
              if (location.address?.isNotEmpty == true)
                _EvacuationWebInfo(
                  icon: Icons.place_outlined,
                  text: location.address!,
                  color: foreground,
                ),
              _EvacuationWebInfo(
                icon: Icons.social_distance,
                text: distanceKm == null
                    ? 'Jarak belum tersedia'
                    : '${distanceKm!.toStringAsFixed(1)} km · jarak garis lurus',
                color: foreground,
              ),
              if (location.capacity != null)
                _EvacuationWebInfo(
                  icon: Icons.people_outline,
                  text: 'Kapasitas: ${location.capacity}',
                  color: foreground,
                ),
              if (location.operationalStatus?.isNotEmpty == true)
                _EvacuationWebInfo(
                  icon: Icons.info_outline,
                  text: 'Status: ${location.operationalStatus}',
                  color: foreground,
                ),
              if (location.facilities?.isNotEmpty == true)
                _EvacuationWebInfo(
                  icon: Icons.fact_check_outlined,
                  text: 'Fasilitas: ${location.facilities!.join(', ')}',
                  color: foreground,
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: Key('evacuation-web-detail-${location.id}'),
                    onPressed: onDetail,
                    icon: const Icon(Icons.info_outline),
                    label: const Text('Lihat detail'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: foreground,
                    ),
                  ),
                  if (showRoute)
                    FilledButton.icon(
                      key: Key('evacuation-web-directions-${location.id}'),
                      onPressed: onDirections,
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text('Buka Google Maps'),
                    ),
                ],
              ),
              if (showRoute)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Petunjuk arah eksternal; rute belum diverifikasi aman dari banjir.',
                    style: TextStyle(
                      fontSize: 12,
                      color: foreground.withValues(alpha: .85),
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

class _EvacuationWebInfo extends StatelessWidget {
  const _EvacuationWebInfo({
    required this.icon,
    required this.text,
    required this.color,
  });
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(text, style: TextStyle(color: color)),
        ),
      ],
    ),
  );
}

IconData _webEvacuationIcon(EvacuationCategory category) => switch (category) {
  EvacuationCategory.evacuationPoint => Icons.place_outlined,
  EvacuationCategory.evacuationRoute => Icons.route_outlined,
  EvacuationCategory.post => Icons.home_work_outlined,
};

String _webEvacuationCategory(EvacuationCategory category) =>
    switch (category) {
      EvacuationCategory.evacuationPoint => 'Titik Evakuasi',
      EvacuationCategory.evacuationRoute => 'Jalur Evakuasi',
      EvacuationCategory.post => 'Posko',
    };
