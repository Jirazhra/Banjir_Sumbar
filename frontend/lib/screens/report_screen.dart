import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/flood_report.dart';
import '../services/report_api_client.dart';
import '../services/report_photo_picker.dart';
import '../services/report_service.dart';
import '../services/admin_map_location_provider.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/report_location_map.dart';
import 'curah_hujan_screen.dart';
import 'donation_screen.dart';

enum _ReportFilter { all, verified, pending }

typedef ReportListLoader = Future<List<FloodReport>> Function();

class ReportScreen extends StatefulWidget {
  const ReportScreen({
    super.key,
    this.photoPicker,
    this.eventTimePicker,
    this.submitter,
    this.reportLoader,
  });

  final ReportPhotoPicker? photoPicker;
  final ReportEventTimePicker? eventTimePicker;
  final ReportSubmitter? submitter;
  final ReportListLoader? reportLoader;

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  final _searchController = TextEditingController();
  _ReportFilter _filter = _ReportFilter.all;
  String _query = '';
  List<FloodReport> _reports = const [];
  bool _loading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<FloodReport> get _visibleReports {
    final visible = _reports.where((report) {
      final statusMatches = switch (_filter) {
        _ReportFilter.all => true,
        _ReportFilter.verified => report.status == FloodReportStatus.verified,
        _ReportFilter.pending => report.status == FloodReportStatus.pending,
      };
      final queryMatches = report.location.toLowerCase().contains(
        _query.trim().toLowerCase(),
      );
      return statusMatches && queryMatches;
    }).toList()..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    return visible;
  }

  Future<void> _loadReports() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final reports =
          await (widget.reportLoader ?? ReportApiClient().fetchReports)();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reports = const [];
        _loading = false;
        _loadError =
            'Daftar laporan gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = _visibleReports;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('report-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Laporan'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('report-settings'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 920),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    SizedBox(
                      height: 48,
                      child: ListView(
                        key: const Key('report-filters'),
                        scrollDirection: Axis.horizontal,
                        children: [
                          _filterChip(
                            _ReportFilter.all,
                            'Semua',
                            const Color(0xFF3B89D9),
                          ),
                          const SizedBox(width: 10),
                          _filterChip(
                            _ReportFilter.verified,
                            'Terverifikasi',
                            const Color(0xFFE7F8EE),
                          ),
                          const SizedBox(width: 10),
                          _filterChip(
                            _ReportFilter.pending,
                            'Menunggu',
                            const Color(0xFFFFF5DE),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('report-search'),
                      controller: _searchController,
                      onChanged: (value) => setState(() => _query = value),
                      decoration: InputDecoration(
                        hintText: 'Cari lokasi',
                        prefixIcon: const Icon(Icons.search),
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
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Laporan warga Sumatra Barat',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(
                          key: Key('report-loading'),
                        ),
                      )
                    : _loadError != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _loadError!,
                                key: const Key('report-load-error'),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                key: const Key('report-retry'),
                                onPressed: _loadReports,
                                child: const Text('Coba lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : reports.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(28),
                          child: Text(
                            'Tidak ada laporan yang sesuai dengan filter atau pencarian.',
                            key: Key('report-empty-state'),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      )
                    : ListView.separated(
                        key: const Key('report-list'),
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                        itemCount: reports.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) => _ReportCard(
                          key: Key('report-card-${reports[index].id}'),
                          report: reports[index],
                          onTap: () => _openDetail(reports[index]),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('report-create'),
        onPressed: _openForm,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Lapor Genangan'),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: const _ReportNavigationBar(),
    );
  }

  Widget _filterChip(_ReportFilter filter, String label, Color idleColor) {
    final selected = _filter == filter;
    return ChoiceChip(
      key: Key('report-filter-${filter.name}'),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      backgroundColor: idleColor,
      selectedColor: filter == _ReportFilter.all ? AppTheme.primary : idleColor,
      labelStyle: TextStyle(
        color: selected && filter == _ReportFilter.all
            ? Colors.white
            : filter == _ReportFilter.verified
            ? const Color(0xFF078247)
            : filter == _ReportFilter.pending
            ? const Color(0xFFAE5A00)
            : AppTheme.textPrimary,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _filter = filter),
    );
  }

  Future<void> _openForm() async {
    final receipt = await Navigator.of(context).push<ReportSubmissionReceipt>(
      MaterialPageRoute<ReportSubmissionReceipt>(
        builder: (_) => ReportFormScreen(
          photoPicker: widget.photoPicker,
          eventTimePicker: widget.eventTimePicker,
          submitter: widget.submitter,
        ),
      ),
    );
    if (receipt != null && mounted) {
      await _loadReports();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          key: const Key('report-saved-dialog'),
          title: const Text('Laporan berhasil dikirim'),
          content: Text(
            'Server menerima laporan ini.\nID: ${receipt.id}\nStatus: ${reportApiStatusLabel(receipt.status)}',
          ),
          actions: [
            FilledButton(
              key: const Key('report-saved-close'),
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    }
  }

  void _openDetail(FloodReport report) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ReportDetailScreen(report: report)),
  );
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.onTap, super.key});

  final FloodReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0xFFE0E7EF)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ReportPhoto(report: report, width: 120, height: 120),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.location,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          report.description,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _StatusBadge(status: report.status),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: Color(0xFFE8EDF2)),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.access_time_outlined,
                    size: 15,
                    color: AppTheme.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Dilaporkan ${formatReportTime(report.reportedAt)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onTap,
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
}

class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({super.key, required this.report});
  final FloodReport report;

  @override
  Widget build(BuildContext context) {
    const muted = AppTheme.textSecondary;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FB),
      appBar: AppBar(
        leading: IconButton(
          key: const Key('report-detail-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('Detail Laporan'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: _ReportPhoto(
                  report: report,
                  width: double.infinity,
                  height: 235,
                  large: true,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _reportPanelDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: AppTheme.primary,
                          size: 19,
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          'LOKASI KEJADIAN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 9),
                    Text(
                      report.location,
                      key: const Key('report-detail-location'),
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.textPrimary,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 13),
                    _StatusBadge(status: report.status),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (report.status == FloodReportStatus.verified &&
                  report.latitude != null &&
                  report.longitude != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: _reportPanelDecoration(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _ReportSectionTitle(
                        icon: Icons.map_outlined,
                        title: 'Titik Lokasi',
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: ReportLocationMap(
                          latitude: report.latitude!,
                          longitude: report.longitude!,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Titik yang ditandai pelapor; lokasi ini bukan verifikasi kejadian.',
                        style: TextStyle(
                          color: muted,
                          fontSize: 12,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _reportPanelDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _ReportSectionTitle(
                      icon: Icons.notes_outlined,
                      title: 'Kondisi Genangan',
                    ),
                    const SizedBox(height: 12),
                    Text(
                      report.description,
                      key: const Key('report-detail-description'),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.65,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _reportPanelDecoration(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _ReportSectionTitle(
                      icon: Icons.info_outline,
                      title: 'Informasi Laporan',
                    ),
                    const SizedBox(height: 12),
                    _DetailInfo(
                      label: 'Waktu kejadian',
                      value:
                          '${formatReportTime(report.occurredAt ?? report.reportedAt)} WIB',
                    ),
                    const Divider(height: 20, color: Color(0xFFE8EDF2)),
                    _DetailInfo(
                      label: 'Waktu pelaporan',
                      value: '${formatReportTime(report.reportedAt)} WIB',
                    ),
                    if (report.floodDepthCm != null) ...[
                      const Divider(height: 20, color: Color(0xFFE8EDF2)),
                      _DetailInfo(
                        label: 'Tinggi genangan',
                        value: '${formatDepth(report.floodDepthCm!)} cm',
                      ),
                    ],
                    const Divider(height: 20, color: Color(0xFFE8EDF2)),
                    _DetailInfo(
                      label: 'Status',
                      value: statusLabel(report.status),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (report.isSimulation)
                const Text(
                  'Data contoh untuk tampilan. Foto ilustrasi bukan bukti kejadian pada lokasi atau waktu laporan ini.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                ),
              if (!report.isSimulation)
                const Text(
                  'Laporan dari masyarakat.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.5),
                ),
              if (report.photoCredit != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    report.photoCredit!,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              if (report.photoSourceUrl != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('report-photo-source'),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: const Text('Sumber foto'),
                    onPressed: () => launchUrl(
                      Uri.parse(report.photoSourceUrl!),
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: const _ReportNavigationBar(),
    );
  }
}

BoxDecoration _reportPanelDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(18),
  border: Border.all(color: const Color(0xFFE2E9F2)),
  boxShadow: const [
    BoxShadow(color: Color(0x0B1D3557), blurRadius: 12, offset: Offset(0, 3)),
  ],
);

class _ReportSectionTitle extends StatelessWidget {
  const _ReportSectionTitle({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: const Color(0xFFEAF3FF),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppTheme.primary, size: 19),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: AppTheme.textPrimary,
          ),
        ),
      ),
    ],
  );
}

class ReportFormScreen extends StatefulWidget {
  const ReportFormScreen({
    super.key,
    this.photoPicker,
    this.eventTimePicker,
    this.submitter,
  });

  final ReportPhotoPicker? photoPicker;
  final ReportEventTimePicker? eventTimePicker;
  final ReportSubmitter? submitter;

  @override
  State<ReportFormScreen> createState() => _ReportFormScreenState();
}

class _ReportFormScreenState extends State<ReportFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _depthController = TextEditingController();
  LatLng? _reportPoint;
  int _mapRecenterToken = 0;
  String? _locationPickerError;
  bool _locating = false;
  Uint8List? _photoBytes;
  String? _photoName;
  String? _photoError;
  DateTime? _eventTime;
  bool _pickingPhoto = false;
  bool _submitting = false;
  String? _submitError;
  Map<String, String> _serverErrors = const {};

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    _depthController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F7FB),
    appBar: AppBar(
      leading: IconButton(
        key: const Key('report-form-back'),
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: const Text('Lapor Genangan'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700),
        child: Form(
          key: _formKey,
          child: ListView(
            key: const Key('report-form-scrollable'),
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 30),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: _reportPanelDecoration(),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _ReportSectionTitle(
                      icon: Icons.edit_note_outlined,
                      title: 'Laporkan Kondisi Genangan',
                    ),
                    SizedBox(height: 9),
                    Text(
                      'Isi informasi kejadian dengan jelas agar laporan dapat diperiksa oleh admin.',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        height: 1.5,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const _ReportSectionTitle(
                icon: Icons.place_outlined,
                title: 'Lokasi Kejadian',
              ),
              const SizedBox(height: 12),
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
                    _serverErrors['location'] ??
                    ReportService.validateLocation(value),
              ),
              const SizedBox(height: 14),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Titik lokasi kejadian (opsional)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        key: const Key('report-use-current-location'),
                        onPressed: _locating ? null : _useCurrentLocation,
                        icon: _locating
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.my_location),
                        label: const Text('Gunakan lokasi saya'),
                      ),
                      if (_locationPickerError != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            _locationPickerError!,
                            key: const Key('report-location-picker-error'),
                            style: const TextStyle(color: Color(0xFFB3261E)),
                          ),
                        ),
                      ReportLocationPicker(
                        point: _reportPoint,
                        recenterToken: _mapRecenterToken,
                        onPointChanged: (point) => setState(() {
                          _reportPoint = point;
                          _locationPickerError = null;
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
                            _serverErrors['latitude'] ??
                                _serverErrors['longitude']!,
                            key: const Key('report-coordinate-error'),
                            style: const TextStyle(
                              color: Color(0xFFB3261E),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      const Text(
                        'Alamat di atas tetap dapat diisi atau diperbaiki secara manual.',
                        style: TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const _ReportSectionTitle(
                icon: Icons.subject_outlined,
                title: 'Deskripsi Kejadian',
              ),
              const SizedBox(height: 12),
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
              const SizedBox(height: 22),
              const _ReportSectionTitle(
                icon: Icons.add_photo_alternate_outlined,
                title: 'Dokumentasi Foto',
              ),
              const SizedBox(height: 12),
              _photoInput(),
              const SizedBox(height: 22),
              const _ReportSectionTitle(
                icon: Icons.event_outlined,
                title: 'Waktu Kejadian',
              ),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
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
                  onTap: _pickEventTime,
                ),
              ),
              if (_eventTime == null ||
                  _serverErrors.containsKey('occurred_at'))
                Padding(
                  padding: const EdgeInsets.only(top: 5, left: 12),
                  child: Text(
                    _serverErrors['occurred_at'] ??
                        'Waktu kejadian wajib diisi.',
                    key: const Key('report-time-error'),
                    style: const TextStyle(
                      color: Color(0xFFB3261E),
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              const _ReportSectionTitle(
                icon: Icons.straighten_outlined,
                title: 'Informasi Tambahan',
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('report-depth-input'),
                controller: _depthController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Tinggi genangan (cm) • opsional',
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
              const SizedBox(height: 18),
              if (_submitError != null)
                Padding(
                  key: const Key('report-submit-error'),
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _submitError!,
                    style: const TextStyle(
                      color: Color(0xFFB3261E),
                      height: 1.4,
                    ),
                  ),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                key: const Key('report-submit'),
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Kirim Laporan'),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: const _ReportNavigationBar(),
  );

  Widget _photoInput() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Foto kondisi genangan',
        style: TextStyle(fontWeight: FontWeight.w600),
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
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                _photoName ?? 'Foto terpilih',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppTheme.textSecondary),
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
          borderRadius: BorderRadius.circular(14),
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
                  'Format gambar • Maksimal 10 MB',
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
    setState(() {
      _locating = true;
      _locationPickerError = null;
    });
    try {
      final point = await const DeviceAdminMapLocationProvider()
          .currentPosition();
      if (!mounted) return;
      setState(() {
        _reportPoint = point;
        _mapRecenterToken++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _locationPickerError = 'Lokasi perangkat tidak tersedia. Izinkan akses lokasi, lalu coba lagi atau pilih titik pada peta.',
      );
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _pickPhoto() async {
    setState(() => _pickingPhoto = true);
    try {
      final selected = await (widget.photoPicker ?? DeviceReportPhotoPicker())
          .pickImage();
      if (selected == null || !mounted) return;
      final bytes = selected.bytes;
      final error = ReportService.validatePhoto(bytes);
      if (error != null) {
        setState(() {
          _photoBytes = null;
          _photoName = null;
          _photoError = error;
        });
        return;
      }
      setState(() {
        _photoBytes = bytes;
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
    } catch (_) {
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
      final receipt = await (widget.submitter ?? ReportApiClient()).sendReport(
        location: _locationController.text,
        description: _descriptionController.text,
        occurredAt: _eventTime!,
        photoBytes: _photoBytes!,
        photoName: _photoName ?? 'report-photo',
        floodDepthCm: depth?.isFinite == true ? depth : null,
        latitude: _reportPoint?.latitude,
        longitude: _reportPoint?.longitude,
      );
      if (!mounted) return;
      Navigator.of(context).pop(receipt);
    } on ReportApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _serverErrors = error.fieldErrors;
        _submitError = error.message;
      });
      _formKey.currentState?.validate();
    } on ReportTransportException catch (error) {
      if (!mounted) return;
      setState(() => _submitError = error.message);
    } on ReportConfigurationException catch (error) {
      if (!mounted) return;
      setState(() => _submitError = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitError = 'Terjadi kesalahan saat mengirim laporan. Isian dan foto tetap tersedia; coba lagi.';
      });
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }
}

class _ReportPhoto extends StatelessWidget {
  const _ReportPhoto({
    required this.report,
    required this.width,
    required this.height,
    this.large = false,
  });
  final FloodReport report;
  final double width;
  final double height;
  final bool large;

  @override
  Widget build(BuildContext context) {
    if (report.photoBytes != null) {
      return SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(large ? 18 : 10),
          child: Image.memory(report.photoBytes!, fit: BoxFit.cover),
        ),
      );
    }
    if (report.photoUrl != null) {
      return SizedBox(
        width: width,
        height: height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(large ? 18 : 10),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: Image.network(
                  report.photoUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stackTrace) => _fallback(context),
                ),
              ),
              if (report.isSimulation && report.photoUrl != null)
                Positioned(
                  left: 0,
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    color: Colors.black54,
                    child: Text(
                      'Foto ilustrasi',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: large ? 12 : 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return _fallback(context);
  }

  Widget _fallback(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE6EEF5),
        borderRadius: BorderRadius.circular(large ? 18 : 10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            size: large ? 42 : 26,
            color: AppTheme.textSecondary,
          ),
          const SizedBox(height: 4),
          Text(
            'Foto tidak tersedia',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: large ? 14 : 10,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});
  final FloodReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      key: Key('report-status-${status.name}'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        border: Border.all(color: color.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        statusLabel(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _DetailInfo extends StatelessWidget {
  const _DetailInfo({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _ReportNavigationBar extends StatelessWidget {
  const _ReportNavigationBar();

  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    key: const Key('report-navigation'),
    currentIndex: 3,
    type: BottomNavigationBarType.fixed,
    selectedItemColor: AppTheme.primary,
    unselectedItemColor: AppTheme.textPrimary,
    onTap: (index) {
      if (index == 0) Navigator.of(context).popUntil((route) => route.isFirst);
      if (index == 1) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CurahHujanScreen()),
        );
      }
      if (index == 2) {
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const DonationScreen()));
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
        activeIcon: Icon(Icons.assignment),
        label: 'Laporan',
      ),
    ],
  );
}

Color statusColor(FloodReportStatus status) => switch (status) {
  FloodReportStatus.verified => const Color(0xFF078247),
  FloodReportStatus.pending => const Color(0xFFAE5A00),
  FloodReportStatus.rejected => const Color(0xFFC62828),
};

String statusLabel(FloodReportStatus status) => switch (status) {
  FloodReportStatus.verified => 'Terverifikasi',
  FloodReportStatus.pending => 'Menunggu',
  FloodReportStatus.rejected => 'Ditolak',
};

String reportApiStatusLabel(String status) => switch (status) {
  'menunggu' => 'Menunggu',
  'terverifikasi' => 'Terverifikasi',
  'ditolak' => 'Ditolak',
  _ => status,
};

String formatReportTime(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')} ${_month(value.month)} ${value.year}, ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String formatDepth(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);

String _month(int month) => const [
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
][month - 1];
