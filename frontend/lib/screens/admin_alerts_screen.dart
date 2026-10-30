import 'package:flutter/material.dart';

import '../models/admin_monitoring_station.dart';
import '../models/alert_announcement.dart';
import '../services/admin_auth_client.dart';
import '../theme/app_theme.dart';

class AdminAlertsScreen extends StatefulWidget {
  const AdminAlertsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<AdminAlertsScreen> createState() => _AdminAlertsScreenState();
}

class _AdminAlertsScreenState extends State<AdminAlertsScreen> {
  bool _loading = true;
  String? _error;
  List<AlertAnnouncement> _alerts = const [];
  List<AdminMonitoringStation> _stations = const [];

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
      final results = await Future.wait([
        widget.client.fetchAdminAlerts(),
        widget.client.fetchStations(),
      ]);
      if (!mounted) return;
      setState(() {
        _alerts = results[0] as List<AlertAnnouncement>;
        _stations = results[1] as List<AdminMonitoringStation>;
        _loading = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _error = error.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Peringatan gagal dimuat. Periksa koneksi lalu coba lagi.';
        _loading = false;
      });
    }
  }

  Future<void> _openForm([AlertAnnouncement? alert]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminAlertFormScreen(
          client: widget.client,
          stations: _stations,
          alert: alert,
          onSessionExpired: widget.onSessionExpired,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  Future<void> _updateState(
    AlertAnnouncement alert, {
    String? status,
    bool? isActive,
  }) async {
    try {
      await widget.client.updateAlert({
        'id': alert.id,
        'title': alert.title,
        'message': alert.message,
        'region_name': alert.regionName,
        'station_id': alert.stationId,
        'source_name': alert.sourceName,
        'status': status ?? alert.status,
        'is_active': isActive ?? alert.isActive,
      });
      if (mounted) await _load();
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perubahan peringatan gagal disimpan.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('admin-alerts-loading')),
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
                    key: const Key('admin-alerts-error'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Coba lagi'),
                  ),
                ],
              ),
            ),
          )
        : Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Peringatan yang dibuat admin. Tidak ada penerbitan otomatis dari pengukuran atau laporan.',
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      key: const Key('admin-alert-create'),
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add_alert),
                      label: const Text('Buat'),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _alerts.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada peringatan.',
                          key: Key('admin-alerts-empty'),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.builder(
                          key: const Key('admin-alerts-list'),
                          padding: const EdgeInsets.all(12),
                          itemCount: _alerts.length,
                          itemBuilder: (context, index) {
                            final alert = _alerts[index];
                            final state = alert.isPublished
                                ? 'Diterbitkan'
                                : 'Draft';
                            return Card(
                              key: Key('admin-alert-${alert.id}'),
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            alert.title,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                        ),
                                        Text(
                                          state,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (alert.locationLabel != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        alert.locationLabel!,
                                        style: const TextStyle(
                                          color: AppTheme.textSecondary,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Text(
                                      'Sumber: ${alert.sourceName} · ${alert.isActive ? 'Aktif' : 'Nonaktif'}',
                                    ),
                                    Text(
                                      'Diperbarui ${_adminAlertWib(alert.updatedAt)}',
                                      style: const TextStyle(
                                        color: AppTheme.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      alignment: WrapAlignment.end,
                                      spacing: 8,
                                      children: [
                                        TextButton.icon(
                                          key: Key(
                                            'admin-alert-edit-${alert.id}',
                                          ),
                                          onPressed: () => _openForm(alert),
                                          icon: const Icon(Icons.edit_outlined),
                                          label: const Text('Ubah'),
                                        ),
                                        if (!alert.isPublished)
                                          OutlinedButton(
                                            key: Key(
                                              'admin-alert-publish-${alert.id}',
                                            ),
                                            onPressed: () => _updateState(
                                              alert,
                                              status: 'published',
                                            ),
                                            child: const Text('Terbitkan'),
                                          ),
                                        if (alert.isPublished)
                                          OutlinedButton(
                                            key: Key(
                                              'admin-alert-active-${alert.id}',
                                            ),
                                            onPressed: () => _updateState(
                                              alert,
                                              isActive: !alert.isActive,
                                            ),
                                            child: Text(
                                              alert.isActive
                                                  ? 'Nonaktifkan'
                                                  : 'Aktifkan',
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
  );
}

class AdminAlertFormScreen extends StatefulWidget {
  const AdminAlertFormScreen({
    super.key,
    required this.client,
    required this.stations,
    required this.onSessionExpired,
    this.alert,
  });
  final AdminAuthClient client;
  final List<AdminMonitoringStation> stations;
  final AlertAnnouncement? alert;
  final VoidCallback onSessionExpired;

  @override
  State<AdminAlertFormScreen> createState() => _AdminAlertFormScreenState();
}

class _AdminAlertFormScreenState extends State<AdminAlertFormScreen> {
  late final TextEditingController _title;
  late final TextEditingController _message;
  late final TextEditingController _region;
  late final TextEditingController _source;
  late String? _stationId;
  late String _status;
  late bool _active;
  final Map<String, String> _errors = {};
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final alert = widget.alert;
    _title = TextEditingController(text: alert?.title ?? '');
    _message = TextEditingController(text: alert?.message ?? '');
    _region = TextEditingController(text: alert?.regionName ?? '');
    _source = TextEditingController(text: alert?.sourceName ?? '');
    _stationId = alert?.stationId;
    _status = alert?.status ?? 'draft';
    _active = alert?.isActive ?? true;
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    _region.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _error = null;
      _errors.clear();
    });
    final payload = <String, Object?>{
      'title': _title.text.trim(),
      'message': _message.text.trim(),
      'region_name': _region.text.trim().isEmpty ? null : _region.text.trim(),
      'station_id': _stationId,
      'source_name': _source.text.trim(),
      'status': _status,
      'is_active': _active,
    };
    try {
      if (widget.alert == null) {
        await widget.client.createAlert(payload);
      } else {
        await widget.client.updateAlert({...payload, 'id': widget.alert!.id});
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) widget.onSessionExpired();
      setState(() {
        _saving = false;
        _error = error.fieldErrors.isEmpty ? error.message : null;
        _errors.addAll(error.fieldErrors);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Peringatan gagal disimpan. Isian tetap tersedia; coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.alert == null ? 'Buat Peringatan' : 'Ubah Peringatan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            TextField(
              key: const Key('alert-title'),
              controller: _title,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: 'Judul',
                errorText: _errors['title'],
              ),
            ),
            TextField(
              key: const Key('alert-message'),
              controller: _message,
              maxLength: 10000,
              minLines: 4,
              maxLines: 10,
              decoration: InputDecoration(
                labelText: 'Pesan peringatan',
                alignLabelWithHint: true,
                errorText: _errors['message'],
              ),
            ),
            TextField(
              key: const Key('alert-region'),
              controller: _region,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: 'Wilayah terkait (opsional)',
                errorText: _errors['region_name'],
              ),
            ),
            DropdownButtonFormField<String?>(
              key: const Key('alert-station'),
              initialValue: _stationId,
              decoration: InputDecoration(
                labelText: 'Pos terkait (opsional)',
                errorText: _errors['station_id'],
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Tidak dikaitkan dengan pos'),
                ),
                ...widget.stations.map(
                  (station) => DropdownMenuItem<String?>(
                    value: station.id,
                    child: Text(
                      '${station.name} · ${station.area}',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _stationId = value),
            ),
            TextField(
              key: const Key('alert-source'),
              controller: _source,
              maxLength: 180,
              decoration: InputDecoration(
                labelText: 'Sumber informasi',
                helperText: 'Cantumkan sumber yang menjadi dasar pesan.',
                errorText: _errors['source_name'],
              ),
            ),
            DropdownButtonFormField<String>(
              key: const Key('alert-publication-state'),
              initialValue: _status,
              decoration: InputDecoration(
                labelText: 'Publikasi',
                errorText: _errors['status'],
              ),
              items: const [
                DropdownMenuItem(
                  value: 'draft',
                  child: Text('Simpan sebagai draft'),
                ),
                DropdownMenuItem(value: 'published', child: Text('Terbitkan')),
              ],
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) setState(() => _status = value);
                    },
            ),
            SwitchListTile(
              key: const Key('alert-active'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Peringatan aktif'),
              subtitle: const Text(
                'Peringatan nonaktif tidak terlihat oleh pengguna.',
              ),
              value: _active,
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _active = value),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(_error!, key: const Key('alert-form-error')),
              ),
            const SizedBox(height: 10),
            FilledButton.icon(
              key: const Key('alert-save'),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
            ),
          ],
        ),
      ),
    ),
  );
}

String _adminAlertWib(DateTime instant) {
  final value = instant.toUtc().add(const Duration(hours: 7));
  String two(int number) => number.toString().padLeft(2, '0');
  return '${two(value.day)}-${two(value.month)}-${value.year} ${two(value.hour)}:${two(value.minute)} WIB';
}
