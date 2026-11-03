part of 'home_web_screen.dart';

enum _StatusWebSort {
  critical,
  nameAscending,
  nameDescending,
  newestMeasurement,
  oldestMeasurement,
  highestReading,
  lowestReading,
}

class StatusSiagaWebScreen extends StatefulWidget {
  const StatusSiagaWebScreen({
    super.key,
    this.sitabaClient,
    this.initialStationId,
    this.newsApiClient,
    this.alertApiClient,
    this.weatherApiClient,
    this.monitoringStationApiClient,
    this.evacuationLocationApiClient,
    this.evacuationOriginProvider,
    this.reportApiClient,
    this.reportLoader,
    this.reportSubmitter,
    this.reportPhotoPicker,
    this.reportEventTimePicker,
    this.reportLocationProvider,
    this.donationApiClient,
    this.volunteerApiClient,
    this.activityApiClient,
    this.settingsLocationPermissionService,
  });

  final SitabaStationApiClient? sitabaClient;
  final String? initialStationId;
  final NewsApiClient? newsApiClient;
  final AlertApiClient? alertApiClient;
  final WeatherApiClient? weatherApiClient;
  final MonitoringStationApiClient? monitoringStationApiClient;
  final EvacuationLocationApiClient? evacuationLocationApiClient;
  final EvacuationOriginProvider? evacuationOriginProvider;
  final ReportApiClient? reportApiClient;
  final ReportListLoader? reportLoader;
  final ReportSubmitter? reportSubmitter;
  final ReportPhotoPicker? reportPhotoPicker;
  final ReportEventTimePicker? reportEventTimePicker;
  final AdminMapLocationProvider? reportLocationProvider;
  final DonationApiClient? donationApiClient;
  final VolunteerApiClient? volunteerApiClient;
  final ActivityApiClient? activityApiClient;
  final LocationPermissionService? settingsLocationPermissionService;

  @override
  State<StatusSiagaWebScreen> createState() => _StatusSiagaWebScreenState();
}

class _StatusSiagaWebScreenState extends State<StatusSiagaWebScreen> {
  late final SitabaStationApiClient _client =
      widget.sitabaClient ?? SitabaStationApiClient();
  late final NewsApiClient _newsClient =
      widget.newsApiClient ?? NewsApiClient();
  final _searchController = TextEditingController();

  SitabaStationsResponse? _response;
  String? _error;
  String? _selectedArea;
  String? _selectedStationId;
  String _query = '';
  _StatusWebSort _sort = _StatusWebSort.critical;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedStationId = widget.initialStationId;
    _loadStations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadStations() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _client.fetchStations();
      if (!mounted) return;
      setState(() {
        _response = response;
        _loading = false;
        if (!response.stations.any(
          (station) => station.id == _selectedStationId,
        )) {
          _selectedStationId = _visibleStations(response.stations)
              .firstOrNull
              ?.id;
        }
      });
    } on SitabaStationApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'Data pos SITABA belum dapat dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  String _areaFor(SitabaStation station) =>
      sitabaAdministrativeArea(station) ?? 'Wilayah belum terverifikasi';

  List<String> _areas(List<SitabaStation> stations) =>
      stations.map(_areaFor).toSet().toList()..sort();

  List<SitabaStation> _visibleStations(List<SitabaStation> source) {
    final stations = source.where((station) {
      return (_selectedArea == null || _selectedArea == _areaFor(station)) &&
          sitabaNameMatches(station, _query);
    }).toList();
    int compareKnownLast<T extends Comparable<T>>(T? a, T? b) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return a.compareTo(b);
    }

    switch (_sort) {
      case _StatusWebSort.critical:
        stations.sort((a, b) {
          final rank = _statusRank(a.status).compareTo(_statusRank(b.status));
          return rank != 0
              ? rank
              : sitabaDisplayName(a.name).compareTo(sitabaDisplayName(b.name));
        });
      case _StatusWebSort.nameAscending:
        stations.sort(
          (a, b) =>
              sitabaDisplayName(a.name).compareTo(sitabaDisplayName(b.name)),
        );
      case _StatusWebSort.nameDescending:
        stations.sort(
          (a, b) =>
              sitabaDisplayName(b.name).compareTo(sitabaDisplayName(a.name)),
        );
      case _StatusWebSort.newestMeasurement:
        stations.sort((a, b) {
          final compared = compareKnownLast(b.measuredAt, a.measuredAt);
          return compared != 0 ? compared : a.id.compareTo(b.id);
        });
      case _StatusWebSort.oldestMeasurement:
        stations.sort((a, b) {
          final compared = compareKnownLast(a.measuredAt, b.measuredAt);
          return compared != 0 ? compared : a.id.compareTo(b.id);
        });
      case _StatusWebSort.highestReading:
        stations.sort((a, b) {
          final compared = compareKnownLast(b.waterLevel, a.waterLevel);
          return compared != 0 ? compared : a.id.compareTo(b.id);
        });
      case _StatusWebSort.lowestReading:
        stations.sort((a, b) {
          final compared = compareKnownLast(a.waterLevel, b.waterLevel);
          return compared != 0 ? compared : a.id.compareTo(b.id);
        });
    }
    return stations;
  }

  int _statusRank(String? status) {
    final match = status == null
        ? null
        : RegExp(
            r'^\s*siaga\s*([1-4])\s*$',
            caseSensitive: false,
          ).firstMatch(status);
    return switch (match?.group(1)) {
      '4' => 0,
      '3' || '2' => 1,
      '1' => 2,
      _ => 3,
    };
  }

  SitabaStation? _selected(List<SitabaStation> visible) {
    if (visible.isEmpty) return null;
    for (final station in visible) {
      if (station.id == _selectedStationId) return station;
    }
    return visible.first;
  }

  void _setArea(String? area, List<SitabaStation> visibleSource) {
    setState(() {
      _selectedArea = area;
      final filtered = _visibleStations(visibleSource);
      if (!filtered.any((station) => station.id == _selectedStationId)) {
        _selectedStationId = filtered.firstOrNull?.id;
      }
    });
  }

  void _setQuery(String value) {
    final query = value.trim();
    final source = _response?.stations ?? const <SitabaStation>[];
    final filtered = source.where((station) {
      return (_selectedArea == null || _selectedArea == _areaFor(station)) &&
          sitabaNameMatches(station, query);
    });
    setState(() {
      _query = query;
      if (!filtered.any((station) => station.id == _selectedStationId)) {
        _selectedStationId = filtered.firstOrNull?.id;
      }
    });
  }

  void _setSort(_StatusWebSort sort) {
    final stations = _visibleStations(
      _response?.stations ?? const <SitabaStation>[],
    );
    setState(() {
      _sort = sort;
      if (stations.isNotEmpty &&
          !stations.any((station) => station.id == _selectedStationId)) {
        _selectedStationId = stations.first.id;
      }
    });
  }

  void _openDestination(BuildContext context, String title) {
    switch (title) {
      case 'Beranda':
        Navigator.of(context).popUntil((route) => route.isFirst);
      case 'Status Siaga':
        return;
      case 'Curah Hujan':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CurahHujanWebScreen(
              monitoringStationApiClient: widget.monitoringStationApiClient,
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Peta Stasiun':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PetaStasiunWebScreen(
              monitoringStationApiClient: widget.monitoringStationApiClient,
              sitabaStationApiClient: widget.sitabaClient,
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Titik Evakuasi':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => TitikEvakuasiWebScreen(
              apiClient: widget.evacuationLocationApiClient,
              originProvider:
                  widget.evacuationOriginProvider ??
                  const DeviceEvacuationOriginProvider(),
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Donasi dan Volunteer':
      case 'Donasi & volunteer':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DonationVolunteerWebScreen(
              donationApiClient: widget.donationApiClient,
              volunteerApiClient: widget.volunteerApiClient,
              activityApiClient: widget.activityApiClient,
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Laporan':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ReportWebScreen(
              apiClient: widget.reportApiClient,
              reportLoader: widget.reportLoader,
              submitter: widget.reportSubmitter,
              photoPicker: widget.reportPhotoPicker,
              eventTimePicker: widget.reportEventTimePicker,
              locationProvider: widget.reportLocationProvider,
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Pengaturan':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => SettingsWebScreen(
              monitoringStationApiClient: widget.monitoringStationApiClient,
              locationPermissionService:
                  widget.settingsLocationPermissionService,
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
      case 'Prakiraan Cuaca':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                PrakiraanCuacaWebScreen(
                  apiClient: widget.weatherApiClient,
                  onNavigate: (destination) =>
                      _openDestination(context, destination),
                ),
          ),
        );
      case 'Berita':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => NewsListScreen(apiClient: _newsClient),
          ),
        );
      case 'Kontak Penting':
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => ContactWebScreen(
              onNavigate: (destination) =>
                  _openDestination(context, destination),
            ),
          ),
        );
    }
  }

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final item in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.title),
                selected: item.title == 'Status Siaga',
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  if (item.title != 'Status Siaga') {
                    _openDestination(context, item.title);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }

  void _openStationDetail(SitabaStation station) {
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
    final response = _response;
    final source = response?.stations ?? const <SitabaStation>[];
    final stations = _visibleStations(source);
    final selected = _selected(stations);

    return Scaffold(
      key: const Key('status-siaga-web-screen'),
      backgroundColor: Colors.white,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 980;
          final sidebarWidth = (constraints.maxWidth * 0.2).clamp(230.0, 315.0);
          final page = wide
              ? _desktopContent(source, stations, selected)
              : _mobileContent(source, stations, selected);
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
                          destinations: _HomeWebScreenState._navigation,
                          selectedTitle: 'Status Siaga',
                          keyPrefix: 'status-web',
                          onSelect: (title) => _openDestination(context, title),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        children: [
                          _WebSearchHeader(
                            controller: _searchController,
                            compact: !wide,
                            hintText: 'Cari Lokasi Status Siaga...',
                            keyPrefix: 'status-web',
                            onSearch: _setQuery,
                            onMenu: () => _showNavigation(context),
                          ),
                          Expanded(
                            child: wide
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      12,
                                      24,
                                      22,
                                    ),
                                    child: page,
                                  )
                                : SingleChildScrollView(
                                    key: const Key('status-web-scroll'),
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      10,
                                      16,
                                      24,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        page,
                                        _WebFooter(
                                          keyPrefix: 'status-web',
                                          onOpenContacts: () =>
                                              _openDestination(
                                                context,
                                                'Kontak Penting',
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                          if (wide)
                            _WebFooter(
                              keyPrefix: 'status-web',
                              onOpenContacts: () => _openDestination(
                                context,
                                'Kontak Penting',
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
    );
  }

  Widget _desktopContent(
    List<SitabaStation> source,
    List<SitabaStation> stations,
    SitabaStation? selected,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _StatusWebTitle(
        response: _response,
        loading: _loading,
        onRefresh: _loading ? null : _loadStations,
      ),
      const SizedBox(height: 12),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 11,
              child: _stationListPane(source, stations, expanded: true),
            ),
            const SizedBox(width: 22),
            Expanded(
              flex: 10,
              child: selected == null
                  ? _emptyDetailPane()
                  : _StatusWebDetailPanel(
                      key: ValueKey(selected.id),
                      station: selected,
                      cacheStale: _response?.cacheStale ?? false,
                      onOpenDetail: () => _openStationDetail(selected),
                    ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _mobileContent(
    List<SitabaStation> source,
    List<SitabaStation> stations,
    SitabaStation? selected,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _StatusWebTitle(
        response: _response,
        loading: _loading,
        onRefresh: _loading ? null : _loadStations,
      ),
      const SizedBox(height: 12),
      _stationListPane(source, stations, expanded: false),
      if (selected != null) ...[
        const SizedBox(height: 16),
        SizedBox(
          height: 540,
          child: _StatusWebDetailPanel(
            key: ValueKey(selected.id),
            station: selected,
            cacheStale: _response?.cacheStale ?? false,
            onOpenDetail: () => _openStationDetail(selected),
          ),
        ),
      ] else ...[
        const SizedBox(height: 16),
        _emptyDetailPane(),
      ],
    ],
  );

  Widget _stationListPane(
    List<SitabaStation> source,
    List<SitabaStation> stations, {
    required bool expanded,
  }) {
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sortDropdown(),
        const SizedBox(height: 8),
        _areaFilters(source),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'Jumlah pos: ${stations.length}',
                key: const Key('status-web-count'),
                style: const TextStyle(color: AppTheme.textSecondary),
              ),
            ),
            if (responseIsStale)
              const Text(
                'Cache lama',
                key: Key('status-web-cache-stale'),
                style: TextStyle(color: Color(0xFF985A11), fontSize: 12),
              ),
          ],
        ),
        if (_error != null && _response != null)
          _StatusWebInlineMessage(
            message: 'Pembaruan gagal. Data cache terakhir ditampilkan.',
            key: const Key('status-web-refresh-error'),
          ),
        if (expanded)
          Expanded(child: _expandedStationList(stations))
        else if (_error != null && _response == null)
          SizedBox(
            height: 220,
            child: _StatusWebError(
              message: _error!,
              onRetry: _loading ? null : _loadStations,
            ),
          )
        else if (_loading && _response == null)
          const SizedBox(
            height: 180,
            child: Center(
              child: CircularProgressIndicator(key: Key('status-web-loading')),
            ),
          )
        else if (stations.isEmpty)
          const _StatusWebInlineMessage(
            key: Key('status-web-empty'),
            message: 'Tidak ada pos yang cocok dengan filter atau pencarian.',
          )
        else
          ..._stationCards(stations),
        if (!expanded && _loading && _response != null)
          const LinearProgressIndicator(
            key: Key('status-web-refresh-progress'),
          ),
      ],
    );
    return list;
  }

  Widget _expandedStationList(List<SitabaStation> stations) {
    if (_error != null && _response == null) {
      return _StatusWebError(
        message: _error!,
        onRetry: _loading ? null : _loadStations,
      );
    }
    if (_loading && _response == null) {
      return const Center(
        child: CircularProgressIndicator(key: Key('status-web-loading')),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadStations,
      child: ListView(
        key: const Key('status-web-station-list'),
        padding: const EdgeInsets.only(top: 2, bottom: 12),
        children: stations.isEmpty
            ? const [
                _StatusWebInlineMessage(
                  key: Key('status-web-empty'),
                  message:
                      'Tidak ada pos yang cocok dengan filter atau pencarian.',
                ),
              ]
            : _stationCards(stations),
      ),
    );
  }

  bool get responseIsStale => _response?.cacheStale ?? false;

  List<Widget> _stationCards(List<SitabaStation> stations) {
    if (stations.isEmpty) return const [];
    return [
      for (final station in stations)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _StatusWebStationCard(
            key: Key('status-web-card-${station.id}'),
            station: station,
            area: _areaFor(station),
            cacheStale: responseIsStale,
            selected: station.id == _selectedStationId,
            onSelect: () => setState(() => _selectedStationId = station.id),
            onOpenDetail: () => _openStationDetail(station),
          ),
        ),
    ];
  }

  Widget _areaFilters(List<SitabaStation> stations) {
    final areas = _areas(stations);
    final entries = <String?>[null, ...areas];
    return SizedBox(
      height: 46,
      child: ScrollConfiguration(
        behavior: const MaterialScrollBehavior().copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.mouse,
            PointerDeviceKind.trackpad,
          },
        ),
        child: ListView.separated(
          key: const Key('status-web-area-filters'),
          scrollDirection: Axis.horizontal,
          itemCount: entries.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final area = entries[index];
            final selected = area == _selectedArea;
            return ChoiceChip(
              key: Key('status-web-area-${area ?? 'all'}'),
              label: Text(area ?? 'Semua'),
              selected: selected,
              showCheckmark: false,
              selectedColor: AppTheme.primary,
              backgroundColor: const Color(0xFFE2EFFB),
              labelStyle: TextStyle(
                color: selected ? Colors.white : AppTheme.textPrimary,
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) => _setArea(area, stations),
            );
          },
        ),
      ),
    );
  }

  Widget _sortDropdown() => DropdownButtonFormField<_StatusWebSort>(
    key: const Key('status-web-sort'),
    isExpanded: true,
    initialValue: _sort,
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.swap_vert, color: Color(0xFF159447)),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
      ),
      filled: true,
      fillColor: const Color(0xFFFAFBFC),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    ),
    items: const [
      DropdownMenuItem(
        value: _StatusWebSort.critical,
        child: Text('Urutan: tingkat bahaya tertinggi'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.newestMeasurement,
        child: Text('Urutan: pengukuran terbaru'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.oldestMeasurement,
        child: Text('Urutan: pengukuran terlama'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.nameAscending,
        child: Text('Urutan: nama pos A-Z'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.nameDescending,
        child: Text('Urutan: nama pos Z-A'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.highestReading,
        child: Text('Urutan: pembacaan tertinggi'),
      ),
      DropdownMenuItem(
        value: _StatusWebSort.lowestReading,
        child: Text('Urutan: pembacaan terendah'),
      ),
    ],
    onChanged: (sort) {
      if (sort != null) _setSort(sort);
    },
  );

  Widget _emptyDetailPane() => Container(
    key: const Key('status-web-empty-detail'),
    alignment: Alignment.center,
    padding: const EdgeInsets.all(24),
    decoration: BoxDecoration(
      color: _HomeWebScreenState._panelColor,
      borderRadius: BorderRadius.circular(18),
    ),
    child: const Text(
      'Pilih pos untuk melihat status dan detail yang tersedia.',
      textAlign: TextAlign.center,
      style: TextStyle(color: AppTheme.textSecondary),
    ),
  );
}

class _StatusWebTitle extends StatelessWidget {
  const _StatusWebTitle({
    required this.response,
    required this.loading,
    required this.onRefresh,
  });

  final SitabaStationsResponse? response;
  final bool loading;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Status Siaga',
                key: const Key('status-web-title'),
                style: TextStyle(
                  fontSize: width >= 980 ? 36 : 28,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF142A3D),
                ),
              ),
            ),
            IconButton(
              key: const Key('status-web-refresh'),
              tooltip: 'Perbarui data',
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        if (response != null)
          Container(
            key: const Key('status-web-source-banner'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE2F1FF),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.water_outlined, color: AppTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sumber: SITABA • ${response!.manager} • Diambil ${_webDateTime(response!.fetchedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                if (response!.cacheStale)
                  const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: Text(
                      'Cache lama',
                      key: Key('status-web-source-stale'),
                      style: TextStyle(
                        color: Color(0xFF985A11),
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          )
        else if (loading)
          const LinearProgressIndicator(
            key: Key('status-web-initial-progress'),
          ),
      ],
    );
  }
}

class _StatusWebStationCard extends StatelessWidget {
  const _StatusWebStationCard({
    required this.station,
    required this.area,
    required this.cacheStale,
    required this.selected,
    required this.onSelect,
    required this.onOpenDetail,
    super.key,
  });

  final SitabaStation station;
  final String area;
  final bool cacheStale;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final knownStatus = station.status?.trim().isNotEmpty ?? false;
    final status = knownStatus
        ? station.status!.trim()
        : 'Status belum tersedia';
    final statusColor = knownStatus
        ? station.statusColor ?? sitabaStatusColor(status)
        : const Color(0xFF687780);
    final stale = cacheStale || station.measurementStale;
    return Material(
      color: selected ? AppTheme.primary : _HomeWebScreenState._panelColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: Key('status-web-select-${station.id}'),
        onTap: onSelect,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 13, 10, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sitabaDisplayName(station.name),
                      key: Key('status-web-name-${station.id}'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: selected
                            ? Colors.white
                            : const Color(0xFF142A3D),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    station.waterLevel == null
                        ? 'Belum tersedia'
                        : _webNumber(station.waterLevel!),
                    key: Key('status-web-level-${station.id}'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: selected ? Colors.white : const Color(0xFF142A3D),
                    ),
                  ),
                  IconButton(
                    key: Key('status-web-detail-${station.id}'),
                    tooltip: 'Buka detail pos',
                    visualDensity: VisualDensity.compact,
                    onPressed: onOpenDetail,
                    icon: Icon(
                      Icons.open_in_new_rounded,
                      color: selected ? Colors.white : AppTheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                '$area • ${station.measuredAt == null ? 'Waktu belum tersedia' : _webDateTime(station.measuredAt!)}',
                key: Key('status-web-location-time-${station.id}'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: selected ? Colors.white70 : AppTheme.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _StatusWebBadge(
                    key: Key('status-web-badge-${station.id}'),
                    label: status,
                    color: statusColor,
                    foreground: knownStatus
                        ? sitabaStatusTextColor(status)
                        : Colors.white,
                  ),
                  if (stale)
                    _StatusWebBadge(
                      key: Key('status-web-stale-${station.id}'),
                      label: 'Data lama',
                      color: const Color(0xFFFFE7B0),
                      foreground: const Color(0xFF6D4A00),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusWebBadge extends StatelessWidget {
  const _StatusWebBadge({
    required this.label,
    required this.color,
    required this.foreground,
    super.key,
  });

  final String label;
  final Color color;
  final Color foreground;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: foreground,
      ),
    ),
  );
}

class _StatusWebDetailPanel extends StatelessWidget {
  const _StatusWebDetailPanel({
    required this.station,
    required this.cacheStale,
    required this.onOpenDetail,
    super.key,
  });

  final SitabaStation station;
  final bool cacheStale;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final knownStatus = station.status?.trim().isNotEmpty ?? false;
    final status = knownStatus
        ? station.status!.trim()
        : 'Status belum tersedia';
    final statusColor = knownStatus
        ? station.statusColor ?? sitabaStatusColor(status)
        : const Color(0xFF687780);
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Material(
        color: _HomeWebScreenState._panelColor,
        child: DefaultTabController(
          key: Key('status-web-detail-panel-${station.id}'),
          length: 4,
          child: Column(
            children: [
              Container(
                color: AppTheme.primary,
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                sitabaDisplayName(station.name),
                                key: const Key('status-web-selected-name'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 25,
                                  height: 1.12,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                '${_areaForStation(station)} • ${station.measuredAt == null ? 'Waktu belum tersedia' : _webDateTime(station.measuredAt!)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          station.waterLevel == null
                              ? 'Belum tersedia'
                              : _webNumber(station.waterLevel!),
                          key: const Key('status-web-selected-level'),
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _StatusWebBadge(
                          key: const Key('status-web-selected-status'),
                          label: status,
                          color: statusColor,
                          foreground: knownStatus
                              ? sitabaStatusTextColor(status)
                              : Colors.white,
                        ),
                        if (cacheStale || station.measurementStale)
                          const _StatusWebBadge(
                            key: Key('status-web-selected-stale'),
                            label: 'Data lama',
                            color: Color(0xFFFFE7B0),
                            foreground: Color(0xFF6D4A00),
                          ),
                        TextButton.icon(
                          key: const Key('status-web-open-detail'),
                          onPressed: onOpenDetail,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Detail pos'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Material(
                color: _HomeWebScreenState._panelColor,
                child: TabBar(
                  key: const Key('status-web-detail-tabs'),
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: AppTheme.primary,
                  unselectedLabelColor: AppTheme.textPrimary,
                  indicatorColor: AppTheme.primary,
                  tabs: const [
                    Tab(text: 'Grafik'),
                    Tab(text: 'Peta'),
                    Tab(text: 'CCTV'),
                    Tab(text: 'Daerah Terdampak'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _StatusWebUnavailableTab(
                      icon: Icons.show_chart_rounded,
                      title: 'Grafik riwayat belum tersedia',
                      description: 'Sumber SITABA pada aplikasi ini menyediakan pembacaan terakhir, bukan data deret waktu.',
                    ),
                    _StatusWebMapTab(station: station),
                    const _StatusWebUnavailableTab(
                      key: Key('status-web-cctv-empty'),
                      icon: Icons.videocam_off_outlined,
                      title: 'CCTV belum tersedia',
                      description:
                          'Tidak ada siaran CCTV terverifikasi untuk pos ini.',
                    ),
                    const _StatusWebUnavailableTab(
                      key: Key('status-web-affected-empty'),
                      icon: Icons.location_searching_rounded,
                      title: 'Daerah terdampak belum tersedia',
                      description: 'Sumber SITABA belum memberikan data daerah terdampak untuk pos ini.',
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

  String _areaForStation(SitabaStation value) =>
      sitabaAdministrativeArea(value) ?? 'Wilayah belum terverifikasi';
}

class _StatusWebUnavailableTab extends StatelessWidget {
  const _StatusWebUnavailableTab({
    required this.icon,
    required this.title,
    required this.description,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppTheme.primary, size: 38),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(
            description,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    ),
  );
}

class _StatusWebMapTab extends StatelessWidget {
  const _StatusWebMapTab({required this.station});
  final SitabaStation station;

  @override
  Widget build(BuildContext context) {
    final point = LatLng(station.latitude, station.longitude);
    return ListView(
      key: const Key('status-web-map-tab'),
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          'Lokasi ${sitabaDisplayName(station.name)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 310,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: FlutterMap(
              key: const Key('status-web-map'),
              options: MapOptions(initialCenter: point, initialZoom: 12),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.example.banjir_sumbar',
                  maxNativeZoom: 19,
                ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: point,
                      width: 44,
                      height: 44,
                      child: const Icon(
                        Icons.location_on,
                        size: 40,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
                RichAttributionWidget(
                  attributions: const [
                    TextSourceAttribution('© OpenStreetMap contributors'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('Koordinat SITABA: ${station.latitude}, ${station.longitude}'),
      ],
    );
  }
}

class _StatusWebError extends StatelessWidget {
  const _StatusWebError({required this.message, required this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            color: AppTheme.primary,
            size: 40,
          ),
          const SizedBox(height: 10),
          Text(
            message,
            key: const Key('status-web-error'),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            key: const Key('status-web-retry'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Coba lagi'),
          ),
        ],
      ),
    ),
  );
}

class _StatusWebInlineMessage extends StatelessWidget {
  const _StatusWebInlineMessage({required this.message, super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(message, textAlign: TextAlign.center),
  );
}

String _webNumber(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toString();

String _webDateTime(DateTime value) {
  final local = value.toLocal();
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
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(local.day)} ${months[local.month - 1]} ${local.year} ${two(local.hour)}:${two(local.minute)} WIB';
}
