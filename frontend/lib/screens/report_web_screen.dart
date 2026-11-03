part of 'home_web_screen.dart';

class ReportWebScreen extends StatefulWidget {
  const ReportWebScreen({
    super.key,
    this.apiClient,
    this.reportLoader,
    this.submitter,
    this.photoPicker,
    this.eventTimePicker,
    this.locationProvider,
    this.onNavigate,
  });

  final ReportApiClient? apiClient;
  final ReportListLoader? reportLoader;
  final ReportSubmitter? submitter;
  final ReportPhotoPicker? photoPicker;
  final ReportEventTimePicker? eventTimePicker;
  final AdminMapLocationProvider? locationProvider;
  final ValueChanged<String>? onNavigate;

  @override
  State<ReportWebScreen> createState() => _ReportWebScreenState();
}

class _ReportWebScreenState extends State<ReportWebScreen> {
  static const _panelBlue = Color(0xFFBCD7F2);
  static const _lineBlue = Color(0xFF91AFCB);
  static const _mapCenter = LatLng(-0.7399, 100.8);

  late final ReportApiClient _api = widget.apiClient ?? ReportApiClient();
  final _headerSearch = TextEditingController();
  final _listSearch = TextEditingController();
  final _mapController = MapController();
  List<FloodReport> _reports = const [];
  String _query = '';
  String? _selectedId;
  _ReportWebFilter _filter = _ReportWebFilter.all;
  bool _loading = true;
  bool _mapReady = false;
  bool _tileError = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _headerSearch.dispose();
    _listSearch.dispose();
    _mapController.dispose();
    super.dispose();
  }

  List<FloodReport> get _visibleReports {
    final query = _query.trim().toLowerCase();
    return _reports.where((report) {
      final statusMatches = switch (_filter) {
        _ReportWebFilter.all => true,
        _ReportWebFilter.verified =>
          report.status == FloodReportStatus.verified,
        _ReportWebFilter.pending => report.status == FloodReportStatus.pending,
      };
      return statusMatches &&
          (query.isEmpty || report.location.toLowerCase().contains(query));
    }).toList()..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
  }

  Future<void> _loadReports() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final reports = await (widget.reportLoader ?? _api.fetchReports)();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _loading = false;
        if (!_visibleReports.any((report) => report.id == _selectedId)) {
          _selectedId = null;
        }
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError =
            'Daftar laporan gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  void _select(FloodReport report) {
    setState(() => _selectedId = report.id);
    final point = _reportPoint(report);
    if (point != null && _mapReady) _mapController.move(point, 13);
  }

  Future<void> _openForm() async {
    final receipt = await Navigator.of(context).push<ReportSubmissionReceipt>(
      MaterialPageRoute<ReportSubmissionReceipt>(
        builder: (_) => ReportWebFormScreen(
          submitter: widget.submitter ?? _api,
          photoPicker: widget.photoPicker,
          eventTimePicker: widget.eventTimePicker,
          locationProvider: widget.locationProvider,
          onNavigate: widget.onNavigate,
        ),
      ),
    );
    if (!mounted || receipt == null) return;
    await _loadReports();
    if (!mounted) return;
    if (_reports.any((report) => report.id == receipt.id)) {
      setState(() => _selectedId = receipt.id);
    }
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('report-web-saved-dialog'),
        title: const Text('Laporan berhasil dikirim'),
        content: Text(
          'Server menerima laporan ini.\nID: ${receipt.id}\nStatus: ${reportApiStatusLabel(receipt.status)}',
        ),
        actions: [
          FilledButton(
            key: const Key('report-web-saved-close'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _openDetail(FloodReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ReportWebDetailScreen(
          report: report,
          onNavigate: widget.onNavigate,
        ),
      ),
    );
  }

  void _setFilter(_ReportWebFilter filter) {
    setState(() {
      _filter = filter;
      if (!_visibleReports.any((report) => report.id == _selectedId)) {
        _selectedId = null;
      }
    });
  }

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final destination in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(destination.icon),
                title: Text(destination.title),
                selected: destination.title == 'Laporan',
                onTap: () {
                  Navigator.pop(sheetContext);
                  if (destination.title != 'Laporan') {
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
    key: const Key('report-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'report-web',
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
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Laporan',
                        keyPrefix: 'report-web',
                        onSelect: (title) {
                          if (title != 'Laporan') {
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
                          hintText: 'Cari lokasi laporan',
                          keyPrefix: 'report-web',
                          onSearch: (query) {
                            _listSearch.text = query;
                            setState(() => _query = query);
                          },
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('report-web-scroll'),
                            child: Column(
                              children: [
                                Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    wide ? 30 : 16,
                                    16,
                                    wide ? 30 : 16,
                                    26,
                                  ),
                                  child: _content(
                                    constraints.maxWidth,
                                    constraints.maxHeight,
                                  ),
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

  Widget _content(double screenWidth, double screenHeight) {
    final reports = _visibleReports;
    final selected = reports
        .where((report) => report.id == _selectedId)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text(
                'Laporan Warga',
                style: TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
              ),
            ),
            FilledButton.icon(
              key: const Key('report-web-create'),
              onPressed: _openForm,
              icon: const Icon(Icons.add),
              label: const Text('Lapor Genangan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                padding: const EdgeInsets.symmetric(horizontal: 22),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final horizontal = constraints.maxWidth >= 680;
            final sort = _latestSortLabel();
            final filters = _filterBar();
            if (!horizontal) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [sort, const SizedBox(height: 12), filters],
              );
            }
            return Row(
              children: [
                Expanded(child: sort),
                const SizedBox(width: 18),
                filters,
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide =
                screenWidth >= 1100 && constraints.maxWidth >= 900;
            final panelHeight = sideBySide
                ? (screenHeight - 310).clamp(320.0, 560.0)
                : 320.0;
            final list = _listPanel(reports, selected, panelHeight);
            final map = _mapPanel(reports, selected, sideBySide, panelHeight + 70);
            if (!sideBySide) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [map, const SizedBox(height: 18), list],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 5, child: list),
                const SizedBox(width: 22),
                Expanded(flex: 7, child: map),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _latestSortLabel() => Container(
    height: 54,
    padding: const EdgeInsets.symmetric(horizontal: 18),
    decoration: BoxDecoration(
      color: const Color(0xFFF9FAFC),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: const Color(0xFFE0E5EB)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1F000000),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: const Row(
      children: [
        Icon(Icons.swap_vert, color: Color(0xFF0AAE66)),
        SizedBox(width: 8),
        Expanded(child: Text('Urutan: Laporan Terbaru')),
        Icon(Icons.keyboard_arrow_down, color: AppTheme.primary),
      ],
    ),
  );

  Widget _filterBar() => Wrap(
    key: const Key('report-web-filters'),
    spacing: 8,
    runSpacing: 8,
    children: [
      _filterChip(_ReportWebFilter.all, 'Semua', AppTheme.primary),
      _filterChip(
        _ReportWebFilter.verified,
        'Terverifikasi',
        const Color(0xFFD7F3E3),
      ),
      _filterChip(
        _ReportWebFilter.pending,
        'Menunggu',
        const Color(0xFFFFF0CF),
      ),
    ],
  );

  Widget _filterChip(_ReportWebFilter filter, String label, Color idleColor) {
    final selected = filter == _filter;
    return ChoiceChip(
      key: Key('report-web-filter-${filter.name}'),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: filter == _ReportWebFilter.all
          ? AppTheme.primary
          : idleColor,
      backgroundColor: idleColor,
      labelStyle: TextStyle(
        color: selected && filter == _ReportWebFilter.all
            ? Colors.white
            : filter == _ReportWebFilter.verified
            ? const Color(0xFF078247)
            : filter == _ReportWebFilter.pending
            ? const Color(0xFFAE5A00)
            : Colors.black87,
        fontWeight: FontWeight.w700,
      ),
      onSelected: (_) => _setFilter(filter),
    );
  }

  Widget _listPanel(
    List<FloodReport> reports,
    FloodReport? selected,
    double listHeight,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('report-web-list-search'),
        controller: _listSearch,
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          hintText: 'Cari lokasi',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    _listSearch.clear();
                    _headerSearch.clear();
                    setState(() => _query = '');
                  },
                  icon: const Icon(Icons.clear),
                ),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: listHeight,
        child: SingleChildScrollView(
          key: const Key('report-web-list-scroll'),
          child: _loading
          ? _messagePanel(
          key: const Key('report-web-loading'),
          icon: Icons.hourglass_top,
          text: 'Memuat laporan…',
          action: const CircularProgressIndicator(),
        )
          : _loadError != null
          ? _messagePanel(
          key: const Key('report-web-load-error'),
          icon: Icons.cloud_off_outlined,
          text: _loadError!,
          action: FilledButton.icon(
            key: const Key('report-web-retry'),
            onPressed: _loadReports,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
          ),
        )
          : reports.isEmpty
          ? _messagePanel(
          key: const Key('report-web-empty'),
          icon: Icons.assignment_outlined,
          text: _reports.isEmpty
              ? 'Belum ada laporan tersedia.'
              : 'Tidak ada laporan yang sesuai dengan filter atau pencarian.',
        )
          : Column(
            children: [
              for (final report in reports)
          _ReportWebCard(
            key: Key('report-web-card-${report.id}'),
            report: report,
            selected: selected?.id == report.id,
            onSelect: () => _select(report),
            onDetail: () => _openDetail(report),
          ),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _mapPanel(
    List<FloodReport> reports,
    FloodReport? selected,
    bool wide,
    double panelHeight,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: SizedBox(
          key: const Key('report-web-map-container'),
          height: panelHeight,
          child: Stack(
            children: [
              FlutterMap(
                key: const Key('report-web-map'),
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: _initialCenter(reports),
                  initialZoom: 8,
                  minZoom: 5,
                  maxZoom: 18,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  onMapReady: () => setState(() => _mapReady = true),
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.banjir_sumbar',
                    maxNativeZoom: 19,
                    errorTileCallback: (_, _, _) {
                      if (mounted && !_tileError) {
                        setState(() => _tileError = true);
                      }
                    },
                  ),
                  MarkerLayer(
                    markers: [
                      for (final report in reports)
                        if (_reportPoint(report) case final point?)
                          Marker(
                            key: Key('report-web-marker-${report.id}'),
                            point: point,
                            width: 46,
                            height: 54,
                            child: Semantics(
                              button: true,
                              label:
                                  '${report.location}, ${statusLabel(report.status)}',
                              child: GestureDetector(
                                key: Key('report-web-marker-hit-${report.id}'),
                                onTap: () => _select(report),
                                child: Icon(
                                  Icons.location_on,
                                  key: Key(
                                    'report-web-marker-icon-${report.id}',
                                  ),
                                  color: _statusMarkerColor(report.status),
                                  size: selected?.id == report.id ? 46 : 40,
                                ),
                              ),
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
                        'Peta dasar gagal dimuat. Daftar laporan tetap tersedia.',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      const Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          _ReportMapLegend(color: Color(0xFF078247), label: 'Terverifikasi'),
          _ReportMapLegend(color: Color(0xFFAE5A00), label: 'Menunggu'),
          _ReportMapLegend(color: Color(0xFFC62828), label: 'Ditolak'),
        ],
      ),
      if (reports.isNotEmpty &&
          reports.every((report) => _reportPoint(report) == null))
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Koordinat tidak tersedia pada laporan yang ditampilkan; tidak ada marker yang dibuat.',
            key: Key('report-web-no-coordinates'),
            style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ),
    ],
  );

  LatLng _initialCenter(List<FloodReport> reports) {
    final points = reports.map(_reportPoint).whereType<LatLng>().toList();
    if (points.isEmpty) return _mapCenter;
    return LatLng(
      points.fold<double>(0, (sum, point) => sum + point.latitude) /
          points.length,
      points.fold<double>(0, (sum, point) => sum + point.longitude) /
          points.length,
    );
  }

  Widget _messagePanel({
    required Key key,
    required IconData icon,
    required String text,
    Widget? action,
  }) => Container(
    key: key,
    width: double.infinity,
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

enum _ReportWebFilter { all, verified, pending }

LatLng? _reportPoint(FloodReport report) =>
    report.latitude == null || report.longitude == null
    ? null
    : LatLng(report.latitude!, report.longitude!);

Color _statusMarkerColor(FloodReportStatus status) => switch (status) {
  FloodReportStatus.verified => const Color(0xFF078247),
  FloodReportStatus.pending => const Color(0xFFAE5A00),
  FloodReportStatus.rejected => const Color(0xFFC62828),
};

class _ReportWebCard extends StatelessWidget {
  const _ReportWebCard({
    super.key,
    required this.report,
    required this.selected,
    required this.onSelect,
    required this.onDetail,
  });

  final FloodReport report;
  final bool selected;
  final VoidCallback onSelect;
  final VoidCallback onDetail;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    color: selected ? const Color(0xFFDCEEFF) : const Color(0xFFBCD7F2),
    elevation: selected ? 3 : 1,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    child: InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ReportWebPhoto(report: report, width: 92, height: 106),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.location,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        report.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, height: 1.35),
                      ),
                      if (report.floodDepthCm != null) ...[
                        const SizedBox(height: 5),
                        Text(
                          'Tinggi genangan ${formatDepth(report.floodDepthCm!)} cm',
                        ),
                      ],
                      const SizedBox(height: 7),
                      _ReportWebStatus(status: report.status),
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 18),
            Row(
              children: [
                const Icon(Icons.access_time_outlined, size: 16),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'Dilaporkan ${formatReportTime(report.reportedAt)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  key: Key('report-web-detail-${report.id}'),
                  onPressed: onDetail,
                  icon: const Icon(Icons.arrow_forward_ios, size: 13),
                  iconAlignment: IconAlignment.end,
                  label: const Text('Lihat Detail'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class _ReportWebPhoto extends StatelessWidget {
  const _ReportWebPhoto({
    required this.report,
    required this.width,
    required this.height,
  });

  final FloodReport report;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    Widget fallback() => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EEF5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: AppTheme.textSecondary,
      ),
    );
    if (report.photoBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          report.photoBytes!,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }
    if (report.photoUrl != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.network(
          report.photoUrl!,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      );
    }
    return fallback();
  }
}

class _ReportWebStatus extends StatelessWidget {
  const _ReportWebStatus({required this.status});
  final FloodReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      key: Key('report-web-status-${status.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ReportMapLegend extends StatelessWidget {
  const _ReportMapLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.location_on, color: color, size: 20),
      const SizedBox(width: 4),
      Text(label, style: const TextStyle(fontSize: 12)),
    ],
  );
}

class ReportWebDetailScreen extends StatefulWidget {
  const ReportWebDetailScreen({
    super.key,
    required this.report,
    this.onNavigate,
  });

  final FloodReport report;
  final ValueChanged<String>? onNavigate;

  @override
  State<ReportWebDetailScreen> createState() => _ReportWebDetailScreenState();
}

class _ReportWebDetailScreenState extends State<ReportWebDetailScreen> {
  final _headerSearch = TextEditingController();

  FloodReport get report => widget.report;
  ValueChanged<String>? get onNavigate => widget.onNavigate;

  @override
  void dispose() {
    _headerSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: Key('report-web-detail-${report.id}'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final footer = _WebFooter(
          keyPrefix: 'report-web-detail',
          onOpenContacts: () => onNavigate?.call('Kontak Penting'),
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: (constraints.maxWidth * .2).clamp(230.0, 315.0),
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Laporan',
                        keyPrefix: 'report-web-detail',
                        onSelect: (title) {
                          if (title != 'Laporan') onNavigate?.call(title);
                        },
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _headerSearch,
                          compact: !wide,
                          hintText: 'Laporan ID ${report.id}',
                          keyPrefix: 'report-web-detail',
                          onSearch: (_) {},
                          onMenu: () => _reportWebShowNavigation(
                            context,
                            onNavigate,
                            current: 'Laporan',
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            key: const Key('report-web-detail-scroll'),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 30 : 16,
                              16,
                              wide ? 30 : 16,
                              28,
                            ),
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    key: const Key('report-web-detail-back'),
                                    tooltip: 'Kembali ke daftar laporan',
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    icon: const Icon(Icons.arrow_back),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      'Detail Laporan',
                                      style: TextStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 940,
                                  ),
                                  child: _detailContent(),
                                ),
                              ),
                              if (!wide) footer,
                            ],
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

  Widget _detailContent() {
    final point = _reportPoint(report);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: _ReportWebPhoto(
            report: report,
            width: double.infinity,
            height: 260,
          ),
        ),
        const SizedBox(height: 16),
        _ReportWebPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ReportWebSectionTitle(
                icon: Icons.place_outlined,
                title: 'Lokasi Kejadian',
              ),
              const SizedBox(height: 10),
              Text(
                report.location,
                key: const Key('report-web-detail-location'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _ReportWebStatus(status: report.status),
            ],
          ),
        ),
        if (report.status == FloodReportStatus.verified && point != null) ...[
          const SizedBox(height: 14),
          _ReportWebPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _ReportWebSectionTitle(
                  icon: Icons.map_outlined,
                  title: 'Titik Lokasi',
                ),
                const SizedBox(height: 12),
                ReportLocationMap(
                  latitude: point.latitude,
                  longitude: point.longitude,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Titik yang ditandai pelapor; lokasi ini bukan verifikasi kejadian.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        _ReportWebPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ReportWebSectionTitle(
                icon: Icons.notes_outlined,
                title: 'Kondisi Genangan',
              ),
              const SizedBox(height: 12),
              Text(
                report.description,
                key: const Key('report-web-detail-description'),
                style: const TextStyle(height: 1.6),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _ReportWebPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ReportWebSectionTitle(
                icon: Icons.info_outline,
                title: 'Informasi Laporan',
              ),
              const SizedBox(height: 12),
              _ReportWebDetailRow(
                label: 'ID laporan',
                value: report.id,
                key: const Key('report-web-detail-id'),
              ),
              const Divider(height: 20),
              _ReportWebDetailRow(
                label: 'Waktu kejadian',
                value:
                    '${formatReportTime(report.occurredAt ?? report.reportedAt)} WIB',
              ),
              const Divider(height: 20),
              _ReportWebDetailRow(
                label: 'Waktu pelaporan',
                value: '${formatReportTime(report.reportedAt)} WIB',
              ),
              if (report.floodDepthCm != null) ...[
                const Divider(height: 20),
                _ReportWebDetailRow(
                  label: 'Tinggi genangan',
                  value: '${formatDepth(report.floodDepthCm!)} cm',
                ),
              ],
              if (point != null) ...[
                const Divider(height: 20),
                _ReportWebDetailRow(
                  label: 'Koordinat',
                  value:
                      '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}',
                ),
              ],
              const Divider(height: 20),
              _ReportWebDetailRow(
                label: 'Status',
                value: statusLabel(report.status),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(
          report.isSimulation
              ? 'Data contoh untuk tampilan. Foto ilustrasi bukan bukti kejadian pada lokasi atau waktu laporan ini.'
              : 'Laporan dari masyarakat.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
        ),
        if (report.photoCredit != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              report.photoCredit!,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        if (report.photoSourceUrl != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('report-web-photo-source'),
              onPressed: () => launchUrl(
                Uri.parse(report.photoSourceUrl!),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new, size: 16),
              label: const Text('Sumber foto'),
            ),
          ),
      ],
    );
  }
}

void _reportWebShowNavigation(
  BuildContext context,
  ValueChanged<String>? onNavigate, {
  required String current,
}) {
  showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final destination in _HomeWebScreenState._navigation)
            ListTile(
              leading: Icon(destination.icon),
              title: Text(destination.title),
              selected: destination.title == current,
              onTap: () {
                Navigator.pop(sheetContext);
                if (destination.title != current) {
                  onNavigate?.call(destination.title);
                }
              },
            ),
        ],
      ),
    ),
  );
}

class _ReportWebPanel extends StatelessWidget {
  const _ReportWebPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE2E9F2)),
      boxShadow: const [
        BoxShadow(
          color: Color(0x08000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: child,
  );
}

class _ReportWebSectionTitle extends StatelessWidget {
  const _ReportWebSectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppTheme.primary, size: 21),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          title,
          softWrap: true,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
    ],
  );
}

class _ReportWebDetailRow extends StatelessWidget {
  const _ReportWebDetailRow({
    super.key,
    required this.label,
    required this.value,
  });
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 170,
        child: Text(
          label,
          style: const TextStyle(color: AppTheme.textSecondary),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ),
    ],
  );
}

class ReportWebFormScreen extends StatefulWidget {
  const ReportWebFormScreen({
    super.key,
    required this.submitter,
    this.photoPicker,
    this.eventTimePicker,
    this.locationProvider,
    this.onNavigate,
  });

  final ReportSubmitter submitter;
  final ReportPhotoPicker? photoPicker;
  final ReportEventTimePicker? eventTimePicker;
  final AdminMapLocationProvider? locationProvider;
  final ValueChanged<String>? onNavigate;

  @override
  State<ReportWebFormScreen> createState() => _ReportWebFormScreenState();
}

class _ReportWebFormScreenState extends State<ReportWebFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _depthController = TextEditingController();
  final _headerSearch = TextEditingController();
  LatLng? _reportPoint;
  int _mapRecenterToken = 0;
  Uint8List? _photoBytes;
  String? _photoName;
  String? _photoError;
  String? _locationError;
  String? _submitError;
  DateTime? _eventTime;
  Map<String, String> _serverErrors = const {};
  bool _locating = false;
  bool _pickingPhoto = false;
  bool _submitting = false;

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    _depthController.dispose();
    _headerSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('report-web-form-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final footer = _WebFooter(
          keyPrefix: 'report-web-form',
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
                      width: (constraints.maxWidth * .2).clamp(230.0, 315.0),
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: 'Laporan',
                        keyPrefix: 'report-web-form',
                        onSelect: (title) {
                          if (title != 'Laporan') {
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
                          hintText: 'Lapor kondisi genangan',
                          keyPrefix: 'report-web-form',
                          onSearch: (_) {},
                          onMenu: () => _reportWebShowNavigation(
                            context,
                            widget.onNavigate,
                            current: 'Laporan',
                          ),
                        ),
                        Expanded(
                          child: ListView(
                            key: const Key('report-web-form-scroll'),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 30 : 16,
                              14,
                              wide ? 30 : 16,
                              28,
                            ),
                            children: [
                              Row(
                                children: [
                                  IconButton(
                                    key: const Key('report-web-form-back'),
                                    tooltip: 'Kembali ke daftar laporan',
                                    onPressed: _submitting
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    icon: const Icon(Icons.arrow_back),
                                  ),
                                  const Expanded(
                                    child: Text(
                                      'Lapor Genangan',
                                      style: TextStyle(
                                        fontSize: 32,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 900,
                                  ),
                                  child: Form(
                                    key: _formKey,
                                    child: _formFields(),
                                  ),
                                ),
                              ),
                              if (!wide) footer,
                            ],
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

  Widget _formFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _ReportWebPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _ReportWebSectionTitle(
              icon: Icons.edit_note_outlined,
              title: 'Laporkan Kondisi Genangan',
            ),
            const SizedBox(height: 8),
            const Text(
              'Isi informasi kejadian dengan jelas agar laporan dapat diperiksa.',
              style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
            ),
          ],
        ),
      ),
      const SizedBox(height: 18),
      const _ReportWebSectionTitle(
        icon: Icons.place_outlined,
        title: 'Lokasi Kejadian',
      ),
      const SizedBox(height: 10),
      TextFormField(
        key: const Key('report-location-input'),
        controller: _locationController,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Lokasi kejadian di Sumatra Barat',
          hintText: 'Contoh: Jalan dan kabupaten/kota',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.location_on_outlined),
        ),
        onChanged: (_) => _clearServerError('location'),
        validator: (value) =>
            _serverErrors['location'] ?? ReportService.validateLocation(value),
      ),
      const SizedBox(height: 12),
      _ReportWebPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Titik lokasi kejadian (opsional)',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('report-use-current-location'),
              onPressed: _locating ? null : _useCurrentLocation,
              icon: _locating
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.my_location),
              label: Text(
                _locating ? 'Mencari lokasi…' : 'Gunakan lokasi saya',
              ),
            ),
            if (_locationError != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  _locationError!,
                  key: const Key('report-location-picker-error'),
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ),
            ReportLocationPicker(
              point: _reportPoint,
              recenterToken: _mapRecenterToken,
              onPointChanged: (point) => setState(() {
                _reportPoint = point;
                _locationError = null;
                _serverErrors = Map<String, String>.of(_serverErrors)
                  ..remove('latitude')
                  ..remove('longitude');
                _submitError = null;
              }),
            ),
            if (_serverErrors['latitude'] != null ||
                _serverErrors['longitude'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _serverErrors['latitude'] ?? _serverErrors['longitude']!,
                  key: const Key('report-coordinate-error'),
                  style: const TextStyle(
                    color: Color(0xFFB3261E),
                    fontSize: 12,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            const Text(
              'Alamat tetap dapat diisi atau diperbaiki secara manual.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
      const SizedBox(height: 20),
      const _ReportWebSectionTitle(
        icon: Icons.subject_outlined,
        title: 'Deskripsi Kejadian',
      ),
      const SizedBox(height: 10),
      TextFormField(
        key: const Key('report-description-input'),
        controller: _descriptionController,
        minLines: 3,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(
          labelText: 'Deskripsi kondisi genangan',
          hintText: 'Jelaskan kondisi yang terlihat',
          border: OutlineInputBorder(),
          alignLabelWithHint: true,
        ),
        onChanged: (_) => _clearServerError('description'),
        validator: (value) =>
            _serverErrors['description'] ??
            ReportService.validateDescription(value),
      ),
      const SizedBox(height: 20),
      const _ReportWebSectionTitle(
        icon: Icons.add_photo_alternate_outlined,
        title: 'Dokumentasi Foto',
      ),
      const SizedBox(height: 10),
      _photoInput(),
      const SizedBox(height: 20),
      const _ReportWebSectionTitle(
        icon: Icons.event_outlined,
        title: 'Waktu Kejadian',
      ),
      const SizedBox(height: 10),
      Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          key: const Key('report-event-time'),
          leading: const Icon(Icons.schedule, color: AppTheme.primary),
          title: const Text('Waktu kejadian'),
          subtitle: Text(
            _eventTime == null
                ? 'Pilih tanggal dan waktu'
                : '${formatReportTime(_eventTime!)} WIB',
          ),
          trailing: const Icon(Icons.calendar_month_outlined),
          onTap: _submitting ? null : _pickEventTime,
        ),
      ),
      if (_eventTime == null || _serverErrors.containsKey('occurred_at'))
        Padding(
          padding: const EdgeInsets.only(top: 5, left: 12),
          child: Text(
            _serverErrors['occurred_at'] ?? 'Waktu kejadian wajib diisi.',
            key: const Key('report-time-error'),
            style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12),
          ),
        ),
      const SizedBox(height: 20),
      const _ReportWebSectionTitle(
        icon: Icons.straighten_outlined,
        title: 'Informasi Tambahan',
      ),
      const SizedBox(height: 10),
      TextFormField(
        key: const Key('report-depth-input'),
        controller: _depthController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        decoration: const InputDecoration(
          labelText: 'Tinggi genangan (cm) · opsional',
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.straighten),
        ),
        onChanged: (_) => _clearServerError('flood_depth_cm'),
        validator: (value) =>
            _serverErrors['flood_depth_cm'] ??
            ReportService.validateFloodDepth(value),
      ),
      const SizedBox(height: 14),
      const Text(
        'Laporan dikirim ke server untuk disimpan.',
        style: TextStyle(color: AppTheme.textSecondary, height: 1.4),
      ),
      const SizedBox(height: 12),
      if (_submitError != null)
        Padding(
          key: const Key('report-submit-error'),
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            _submitError!,
            style: const TextStyle(color: Color(0xFFB3261E), height: 1.4),
          ),
        ),
      FilledButton(
        key: const Key('report-submit'),
        onPressed: _submitting ? null : _submit,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: _submitting
            ? const SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Text('Kirim Laporan'),
      ),
      const SizedBox(height: 22),
    ],
  );

  Widget _photoInput() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Foto kondisi genangan',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      if (_photoBytes != null) ...[
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.memory(
            _photoBytes!,
            key: const Key('report-photo-preview'),
            width: double.infinity,
            height: 190,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox(
              height: 130,
              child: Center(child: Icon(Icons.broken_image_outlined)),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                _photoName ?? 'Foto terpilih',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton.icon(
              key: const Key('report-photo-replace'),
              onPressed: _pickingPhoto ? null : _pickPhoto,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Ganti'),
            ),
            IconButton(
              key: const Key('report-photo-remove'),
              tooltip: 'Hapus foto',
              onPressed: () => setState(() {
                _photoBytes = null;
                _photoName = null;
                _photoError = 'Pilih foto kondisi genangan.';
              }),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ] else
        InkWell(
          key: const Key('report-photo-picker'),
          onTap: _pickingPhoto ? null : _pickPhoto,
          child: Container(
            height: 142,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: const Color(0xFFB8C4D0)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _pickingPhoto
                    ? const CircularProgressIndicator()
                    : const Icon(
                        Icons.add_a_photo_outlined,
                        size: 34,
                        color: AppTheme.primary,
                      ),
                const SizedBox(height: 7),
                const Text('Pilih foto dari perangkat'),
                const Text(
                  'Format gambar · Maksimal 10 MB',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      if (_photoError != null || _serverErrors.containsKey('photo'))
        Padding(
          padding: const EdgeInsets.only(top: 5, left: 12),
          child: Text(
            _photoError ?? _serverErrors['photo']!,
            key: const Key('report-photo-error'),
            style: const TextStyle(color: Color(0xFFB3261E), fontSize: 12),
          ),
        ),
    ],
  );

  void _clearServerError(String field) {
    if (!_serverErrors.containsKey(field) && _submitError == null) return;
    setState(() {
      _serverErrors = Map<String, String>.of(_serverErrors)..remove(field);
      _submitError = null;
    });
    _formKey.currentState?.validate();
  }

  Future<void> _useCurrentLocation() async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final point =
          await (widget.locationProvider ??
                  const DeviceAdminMapLocationProvider())
              .currentPosition();
      if (!mounted) return;
      setState(() {
        _reportPoint = point;
        _mapRecenterToken++;
        _locationError = null;
      });
    } on Object {
      if (!mounted) return;
      setState(
        () => _locationError = 'Lokasi perangkat tidak tersedia. Izin mungkin ditolak; pilih titik pada peta atau isi alamat secara manual.',
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickPhoto() async {
    if (_pickingPhoto || _submitting) return;
    setState(() => _pickingPhoto = true);
    try {
      final selected = await (widget.photoPicker ?? DeviceReportPhotoPicker())
          .pickImage();
      if (selected == null || !mounted) return;
      final error = ReportService.validatePhoto(selected.bytes);
      if (error != null) {
        setState(() {
          _photoBytes = null;
          _photoName = null;
          _photoError = error;
        });
        return;
      }
      setState(() {
        _photoBytes = selected.bytes;
        _photoName = selected.name;
        _photoError = null;
        _serverErrors = Map<String, String>.of(_serverErrors)..remove('photo');
        _submitError = null;
      });
    } on PlatformException catch (error) {
      if (mounted) {
        setState(
          () => _photoError =
              'Foto tidak dapat dipilih: ${error.message ?? 'coba lagi.'}',
        );
      }
    } on Object {
      if (mounted) {
        setState(
          () =>
              _photoError = 'Foto tidak dapat dibuka. Pilih file gambar lain.',
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<void> _pickEventTime() async {
    final now = DateTime.now();
    final chosen = await (widget.eventTimePicker ?? pickReportEventTime)(
      context,
      _eventTime,
    );
    if (!mounted || chosen == null) return;
    if (chosen.isAfter(now)) {
      setState(() => _eventTime = null);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Waktu kejadian tidak boleh melebihi waktu sekarang.'),
        ),
      );
      return;
    }
    setState(() {
      _eventTime = chosen;
      _serverErrors = Map<String, String>.of(_serverErrors)
        ..remove('occurred_at');
      _submitError = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    final valid = _formKey.currentState?.validate() ?? false;
    final photoError = ReportService.validatePhoto(_photoBytes);
    setState(() => _photoError = photoError);
    if (!valid || _eventTime == null || photoError != null) {
      if (_eventTime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Lengkapi waktu kejadian dan foto sebelum melanjutkan.',
            ),
          ),
        );
      }
      return;
    }
    final depth = ReportService.parseFloodDepth(_depthController.text);
    setState(() {
      _submitting = true;
      _submitError = null;
      _serverErrors = const {};
    });
    try {
      final receipt = await widget.submitter.sendReport(
        location: _locationController.text,
        description: _descriptionController.text,
        occurredAt: _eventTime!,
        photoBytes: _photoBytes!,
        photoName: _photoName ?? 'report-photo',
        floodDepthCm: depth?.isFinite == true ? depth : null,
        latitude: _reportPoint?.latitude,
        longitude: _reportPoint?.longitude,
      );
      if (mounted) Navigator.of(context).pop(receipt);
    } on ReportApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _serverErrors = error.fieldErrors;
        _submitError = error.message;
      });
      _formKey.currentState?.validate();
    } on ReportTransportException catch (error) {
      if (mounted) setState(() => _submitError = error.message);
    } on ReportConfigurationException catch (error) {
      if (mounted) setState(() => _submitError = error.message);
    } on Object {
      if (mounted) {
        setState(
          () => _submitError = 'Terjadi kesalahan saat mengirim laporan. Isian dan foto tetap tersedia; coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}
