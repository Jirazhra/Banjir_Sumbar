import 'package:flutter/material.dart';

import '../models/alert_announcement.dart';
import '../services/alert_api_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../theme/app_theme.dart';
import 'status_siaga_screen.dart';

class AlertsScreen extends StatefulWidget {
  const AlertsScreen({
    super.key,
    required this.apiClient,
    required this.stationApiClient,
  });

  final AlertApiClient apiClient;
  final MonitoringStationApiClient stationApiClient;

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  bool _loading = true;
  String? _error;
  List<AlertAnnouncement> _alerts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final alerts = await widget.apiClient.fetchPublished();
      if (!mounted) return;
      setState(() {
        _alerts = alerts;
        _loading = false;
      });
    } on AlertApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Daftar peringatan gagal dimuat. Coba lagi.';
        _loading = false;
      });
    }
  }

  void _openDetail(AlertAnnouncement alert) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          AlertDetailScreen(apiClient: widget.apiClient, alertId: alert.id),
    ),
  );

  void _openStatus() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => StatusSiagaScreen(apiClient: widget.stationApiClient),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('alerts-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Peringatan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('alerts-open-station-status'),
          tooltip: 'Buka Status Siaga pos',
          onPressed: _openStatus,
          icon: const Icon(Icons.water_drop_outlined),
        ),
        IconButton(
          key: const Key('alerts-refresh'),
          tooltip: 'Muat ulang peringatan',
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('alerts-loading')),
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
                    size: 42,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    key: const Key('alerts-error'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('alerts-retry'),
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        : _alerts.isEmpty
        ? ListView(
            key: const Key('alerts-empty-page'),
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 36),
              const Icon(
                Icons.notifications_none,
                size: 54,
                color: AppTheme.primary,
              ),
              const SizedBox(height: 12),
              const Text(
                'Belum ada peringatan yang diterbitkan dan aktif.',
                key: Key('alerts-empty'),
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'Peringatan dibaca di dalam aplikasi. Push notification belum tersedia.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 18),
            ],
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              key: const Key('alerts-list'),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.info_outline, color: AppTheme.primary),
                        const SizedBox(width: 9),
                        const Expanded(
                          child: Text(
                            'Informasi ini diterbitkan admin secara manual. Push notification belum tersedia.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                for (final alert in _alerts)
                  Card(
                    key: Key('alert-card-${alert.id}'),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _openDetail(alert),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              alert.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (alert.locationLabel != null) ...[
                              const SizedBox(height: 5),
                              Text(
                                alert.locationLabel!,
                                style: const TextStyle(
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              alert.message,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Sumber: ${alert.sourceName}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                            Text(
                              'Diterbitkan ${_alertWib(alert.publishedAt ?? alert.updatedAt)}',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
  );
}

class AlertDetailScreen extends StatefulWidget {
  const AlertDetailScreen({
    super.key,
    required this.apiClient,
    required this.alertId,
  });
  final AlertApiClient apiClient;
  final String alertId;

  @override
  State<AlertDetailScreen> createState() => _AlertDetailScreenState();
}

class _AlertDetailScreenState extends State<AlertDetailScreen> {
  AlertAnnouncement? _alert;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final alert = await widget.apiClient.fetchDetail(widget.alertId);
      if (!mounted) return;
      setState(() {
        _alert = alert;
        _loading = false;
      });
    } on AlertApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Detail peringatan gagal dimuat.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detail Peringatan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Muat ulang',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('alert-detail-loading')),
          )
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, key: const Key('alert-detail-error')),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _load,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        : _alert == null
        ? const SizedBox.shrink()
        : ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Text(
                _alert!.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (_alert!.locationLabel != null) ...[
                const SizedBox(height: 8),
                Text('Wilayah/pos: ${_alert!.locationLabel}'),
              ],
              const SizedBox(height: 18),
              Text(
                _alert!.message,
                key: const Key('alert-detail-message'),
                style: const TextStyle(height: 1.5),
              ),
              const SizedBox(height: 22),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sumber informasi: ${_alert!.sourceName}'),
                      const SizedBox(height: 6),
                      Text(
                        'Diterbitkan: ${_alertWib(_alert!.publishedAt ?? _alert!.updatedAt)}',
                      ),
                      if (_alert!.updatedAt != _alert!.publishedAt) ...[
                        const SizedBox(height: 6),
                        Text('Diperbarui: ${_alertWib(_alert!.updatedAt)}'),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
  );
}

String _alertWib(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(value.day)}-${two(value.month)}-${value.year} ${two(value.hour)}:${two(value.minute)} WIB';
}
