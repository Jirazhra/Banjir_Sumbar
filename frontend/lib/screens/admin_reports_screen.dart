import 'package:flutter/material.dart';

import '../models/flood_report.dart';
import '../services/admin_auth_client.dart';
import '../theme/app_theme.dart';
import '../widgets/report_location_map.dart';

enum _AdminReportFilter { all, pending, verified, rejected }

class AdminReportsScreen extends StatefulWidget {
  const AdminReportsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<AdminReportsScreen> createState() => _AdminReportsScreenState();
}

class _AdminReportsScreenState extends State<AdminReportsScreen> {
  final _search = TextEditingController();
  List<FloodReport> _reports = const [];
  _AdminReportFilter _filter = _AdminReportFilter.all;
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _sessionExpired = false;

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    if (_sessionExpired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final reports = await widget.client.fetchReports();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _loading = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _sessionExpired = error.statusCode == 401;
        _error = _sessionExpired
            ? 'Sesi admin berakhir. Login kembali untuk melanjutkan.'
            : error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Daftar laporan gagal dimuat. Periksa koneksi lalu coba lagi.';
      });
    }
  }

  List<FloodReport> get _visibleReports => _reports.where((report) {
    final matchesStatus = switch (_filter) {
      _AdminReportFilter.all => true,
      _AdminReportFilter.pending => report.status == FloodReportStatus.pending,
      _AdminReportFilter.verified =>
        report.status == FloodReportStatus.verified,
      _AdminReportFilter.rejected =>
        report.status == FloodReportStatus.rejected,
    };
    return matchesStatus &&
        report.location.toLowerCase().contains(_query.trim().toLowerCase());
  }).toList()..sort((a, b) => b.reportedAt.compareTo(a.reportedAt));

  void _openDetail(FloodReport report) {
    Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminReportDetailScreen(
          client: widget.client,
          report: report,
          onReportChanged: _loadReports,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final reports = _visibleReports;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Laporan Warga',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        key: const Key('admin-reports-refresh'),
                        tooltip: 'Muat ulang',
                        onPressed: _loading || _sessionExpired
                            ? null
                            : _loadReports,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 46,
                    child: ListView(
                      key: const Key('admin-report-filters'),
                      scrollDirection: Axis.horizontal,
                      children: [
                        _filterChip(_AdminReportFilter.all, 'Semua'),
                        _filterChip(_AdminReportFilter.pending, 'Menunggu'),
                        _filterChip(
                          _AdminReportFilter.verified,
                          'Terverifikasi',
                        ),
                        _filterChip(_AdminReportFilter.rejected, 'Ditolak'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('admin-report-search'),
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Cari lokasi laporan',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Hapus pencarian',
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.clear),
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      isDense: true,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildContent(reports)),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(_AdminReportFilter filter, String label) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      key: Key('admin-filter-${filter.name}'),
      label: Text(label),
      selected: _filter == filter,
      onSelected: (_) => setState(() => _filter = filter),
      selectedColor: AppTheme.primary,
      labelStyle: TextStyle(
        color: _filter == filter ? Colors.white : AppTheme.textPrimary,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _buildContent(List<FloodReport> reports) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('admin-reports-loading')),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                key: const Key('admin-reports-error'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              if (_sessionExpired)
                FilledButton(
                  key: const Key('admin-reports-login-again'),
                  onPressed: widget.onSessionExpired,
                  child: const Text('Login kembali'),
                )
              else
                FilledButton(
                  key: const Key('admin-reports-retry'),
                  onPressed: _loadReports,
                  child: const Text('Coba lagi'),
                ),
            ],
          ),
        ),
      );
    }
    if (reports.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text(
            'Belum ada laporan yang sesuai dengan filter atau pencarian.',
            key: Key('admin-reports-empty'),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.separated(
      key: const Key('admin-reports-list'),
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: reports.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _AdminReportCard(
        key: Key('admin-report-card-${reports[index].id}'),
        report: reports[index],
        onTap: () => _openDetail(reports[index]),
      ),
    );
  }
}

class _AdminReportCard extends StatelessWidget {
  const _AdminReportCard({
    required this.report,
    required this.onTap,
    super.key,
  });
  final FloodReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 2,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: const BorderSide(color: Color(0xFFB6B6B6)),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(
                width: 76,
                height: 76,
                child: report.photoUrl == null
                    ? const ColoredBox(
                        color: Color(0xFFE6EEF5),
                        child: Icon(Icons.image_not_supported_outlined),
                      )
                    : Image.network(
                        report.photoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(
                          color: Color(0xFFE6EEF5),
                          child: Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
              ),
            ),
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
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Dilaporkan: ${_formatAdminTime(report.reportedAt)} WIB',
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 7),
                  _AdminStatusBadge(status: report.status),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}

class AdminReportDetailScreen extends StatefulWidget {
  const AdminReportDetailScreen({
    super.key,
    required this.client,
    required this.report,
    required this.onReportChanged,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final FloodReport report;
  final Future<void> Function() onReportChanged;
  final VoidCallback onSessionExpired;

  @override
  State<AdminReportDetailScreen> createState() =>
      _AdminReportDetailScreenState();
}

class _AdminReportDetailScreenState extends State<AdminReportDetailScreen> {
  late FloodReport _report = widget.report;
  final _reasonController = TextEditingController();
  bool _submitting = false;
  bool _sessionExpired = false;
  String? _error;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<bool> _confirmVerification() async =>
      await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Verifikasi laporan?'),
          content: const Text(
            'Status laporan akan berubah menjadi Terverifikasi.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('admin-confirm-verify'),
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Verifikasi'),
            ),
          ],
        ),
      ) ??
      false;

  Future<String?> _requestRejectionReason() async {
    String? validationError;
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Tolak laporan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tuliskan alasan penolakan (5–500 karakter).'),
              const SizedBox(height: 12),
              TextField(
                key: const Key('admin-rejection-reason'),
                controller: _reasonController,
                maxLength: 500,
                minLines: 3,
                maxLines: 5,
                onChanged: (_) => setDialogState(() => validationError = null),
                decoration: InputDecoration(
                  hintText: 'Alasan penolakan',
                  border: const OutlineInputBorder(),
                  errorText: validationError,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            FilledButton(
              key: const Key('admin-confirm-reject'),
              onPressed: () {
                final reason = _reasonController.text.trim();
                if (reason.length < 5) {
                  setDialogState(
                    () => validationError = 'Alasan minimal 5 karakter.',
                  );
                  return;
                }
                Navigator.pop(dialogContext, reason);
              },
              child: const Text('Tolak laporan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeStatus(String status, {String? reason}) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.client.updateReportStatus(
        reportId: _report.id,
        status: status,
        rejectionReason: reason,
      );
      if (!mounted) return;
      final updatedStatus = status == 'terverifikasi'
          ? FloodReportStatus.verified
          : FloodReportStatus.rejected;
      setState(() {
        _report = _report.copyWith(status: updatedStatus);
        _submitting = false;
      });
      if (status == 'ditolak') _reasonController.clear();
      await widget.onReportChanged();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Status laporan diperbarui menjadi ${_statusText(updatedStatus)}.',
            ),
          ),
        );
      }
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _sessionExpired = error.statusCode == 401;
        _error = _sessionExpired
            ? 'Sesi admin berakhir. Login kembali untuk melanjutkan.'
            : error.message;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = 'Status gagal diperbarui. Periksa koneksi lalu coba lagi.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('admin-report-detail-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Detail Laporan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 230,
                child: _report.photoUrl == null
                    ? const ColoredBox(
                        color: Color(0xFFE6EEF5),
                        child: Icon(
                          Icons.image_not_supported_outlined,
                          size: 46,
                        ),
                      )
                    : Image.network(
                        _report.photoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const ColoredBox(
                          color: Color(0xFFE6EEF5),
                          child: Center(
                            child: Icon(
                              Icons.image_not_supported_outlined,
                              size: 46,
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _report.location,
              key: const Key('admin-report-detail-location'),
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _report.description,
              key: const Key('admin-report-detail-description'),
              style: const TextStyle(height: 1.5),
            ),
            if (_report.latitude != null && _report.longitude != null) ...[
              const SizedBox(height: 14),
              ReportLocationMap(
                latitude: _report.latitude!,
                longitude: _report.longitude!,
              ),
              const SizedBox(height: 6),
              const Text(
                'Titik yang ditandai pelapor; bukan verifikasi kejadian.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            _AdminDetailInfo(
              label: 'Waktu kejadian',
              value:
                  '${_formatAdminTime(_report.occurredAt ?? _report.reportedAt)} WIB',
            ),
            _AdminDetailInfo(
              label: 'Waktu pelaporan',
              value: '${_formatAdminTime(_report.reportedAt)} WIB',
            ),
            if (_report.floodDepthCm != null)
              _AdminDetailInfo(
                label: 'Tinggi genangan',
                value: '${_formatAdminDepth(_report.floodDepthCm!)} cm',
              ),
            _AdminDetailInfo(
              label: 'Status',
              value: _statusText(_report.status),
            ),
            if (_sessionExpired)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: FilledButton(
                  key: const Key('admin-detail-login-again'),
                  onPressed: widget.onSessionExpired,
                  child: const Text('Login kembali'),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  key: const Key('admin-detail-action-error'),
                  style: const TextStyle(color: Color(0xFFB3261E)),
                ),
              ),
            if (_report.status == FloodReportStatus.pending &&
                !_sessionExpired) ...[
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('admin-verify-report'),
                      onPressed: _submitting
                          ? null
                          : () async {
                              if (await _confirmVerification()) {
                                await _changeStatus('terverifikasi');
                              }
                            },
                      icon: const Icon(Icons.verified_outlined),
                      label: _submitting
                          ? const Text('Memproses...')
                          : const Text('Verifikasi'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('admin-reject-report'),
                      onPressed: _submitting
                          ? null
                          : () async {
                              final reason = await _requestRejectionReason();
                              if (reason != null) {
                                await _changeStatus('ditolak', reason: reason);
                              }
                            },
                      icon: const Icon(Icons.close),
                      label: const Text('Tolak'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class _AdminDetailInfo extends StatelessWidget {
  const _AdminDetailInfo({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 145,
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

class _AdminStatusBadge extends StatelessWidget {
  const _AdminStatusBadge({required this.status});
  final FloodReportStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      FloodReportStatus.pending => const Color(0xFFAE5A00),
      FloodReportStatus.verified => const Color(0xFF078247),
      FloodReportStatus.rejected => const Color(0xFFC62828),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _statusText(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

String _statusText(FloodReportStatus status) => switch (status) {
  FloodReportStatus.pending => 'Menunggu',
  FloodReportStatus.verified => 'Terverifikasi',
  FloodReportStatus.rejected => 'Ditolak',
};

String _formatAdminTime(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'][value.month - 1]} ${value.year}, ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

String _formatAdminDepth(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1);
