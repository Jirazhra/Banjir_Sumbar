import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/activity_document.dart';
import '../models/volunteer_program.dart';
import '../services/admin_auth_client.dart';
import '../services/report_photo_picker.dart';
import '../theme/app_theme.dart';

class AdminActivitiesScreen extends StatefulWidget {
  const AdminActivitiesScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  @override
  State<AdminActivitiesScreen> createState() => _AdminActivitiesScreenState();
}

class _AdminActivitiesScreenState extends State<AdminActivitiesScreen> {
  bool _loading = true, _expired = false;
  String? _error;
  List<ActivityDocument> _items = const [];
  Future<void> _load() async {
    if (_expired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await widget.client.fetchAdminActivities();
      if (mounted) setState(() => _items = rows);
    } on AdminAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _expired = e.statusCode == 401;
        _error = _expired ? 'Sesi admin berakhir. Login kembali.' : e.message;
      });
      if (_expired) widget.onSessionExpired();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Daftar kegiatan gagal dimuat. Coba lagi.');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit([ActivityDocument? item]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminActivityFormScreen(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
          activity: item,
        ),
      ),
    );
    if (saved == true && mounted) _load();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1050),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Dokumentasi Kegiatan',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton.filledTonal(
                  key: const Key('admin-activities-refresh'),
                  tooltip: 'Muat ulang',
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('admin-activities-add'),
                  onPressed: _loading ? null : () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah Kegiatan'),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      key: Key('admin-activities-loading'),
                    ),
                  )
                : _error != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, key: const Key('admin-activities-error')),
                        if (!_expired)
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Coba lagi'),
                          ),
                      ],
                    ),
                  )
                : _items.isEmpty
                ? const Center(
                    child: Text(
                      'Belum ada dokumentasi kegiatan.',
                      key: Key('admin-activities-empty'),
                    ),
                  )
                : ListView.builder(
                    key: const Key('admin-activities-list'),
                    padding: const EdgeInsets.all(14),
                    itemCount: _items.length,
                    itemBuilder: (context, i) {
                      final a = _items[i];
                      return Card(
                        key: Key('admin-activity-${a.id}'),
                        child: ListTile(
                          title: Text(
                            a.title,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${formatActivityDate(a.eventDate)} Â· ${a.status == 'published' ? 'Terbit' : 'Draft'}',
                          ),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: () => _edit(a),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}

class AdminActivityFormScreen extends StatefulWidget {
  const AdminActivityFormScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.activity,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final ActivityDocument? activity;
  @override
  State<AdminActivityFormScreen> createState() =>
      _AdminActivityFormScreenState();
}

class _AdminActivityFormScreenState extends State<AdminActivityFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.activity?.title);
  late final _summary = TextEditingController(text: widget.activity?.summary);
  late final _content = TextEditingController(text: widget.activity?.content);
  late final _location = TextEditingController(text: widget.activity?.location);
  late final _source = TextEditingController(text: widget.activity?.sourceName);
  late final _organizer = TextEditingController(
    text: widget.activity?.organizer,
  );
  late final _image = TextEditingController(
    text: widget.activity?.hasUploadedImage == true
        ? ''
        : widget.activity?.imageUrl,
  );
  late String _status = widget.activity?.status ?? 'draft';
  late DateTime? _date = widget.activity?.eventDate.toUtc().add(
    const Duration(hours: 7),
  );
  String? _programId;
  List<VolunteerProgram> _programs = const [];
  bool _loadingPrograms = true, _saving = false;
  String? _error;
  Map<String, String> _fieldErrors = {};
  ReportPhotoSelection? _selected;
  final _picker = ImagePicker();
  @override
  void initState() {
    super.initState();
    _programId = widget.activity?.volunteerProgramId;
    _loadPrograms();
  }

  @override
  void dispose() {
    for (final c in [
      _title,
      _summary,
      _content,
      _location,
      _source,
      _organizer,
      _image,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadPrograms() async {
    try {
      final rows = await widget.client.fetchAdminVolunteerPrograms();
      if (mounted) {
        setState(
          () => _programs = rows.where((p) => p.status == 'published').toList(),
        );
      }
    } on AdminAuthException catch (e) {
      if (e.statusCode == 401) {
        widget.onSessionExpired();
      } else if (mounted) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Daftar program Volunteer opsional gagal dimuat.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPrograms = false);
    }
  }

  String? _required(String? v, String field, int max) {
    final x = v?.trim() ?? '';
    if (x.isEmpty) return 'Wajib diisi.';
    if (x.length > max) return 'Maksimal $max karakter.';
    return _fieldErrors[field];
  }

  String? _imageValidator(String? v) {
    if (_selected != null || (v?.trim().isEmpty ?? true)) {
      return _fieldErrors['image_url'];
    }
    final u = Uri.tryParse(v?.trim() ?? '');
    if (u == null ||
        !u.isAbsolute ||
        !['http', 'https'].contains(u.scheme) ||
        u.host.isEmpty) {
      return 'Gunakan URL gambar http/https yang valid.';
    }
    return _fieldErrors['image_url'];
  }

  Future<void> _chooseImage() async {
    final f = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (mounted) {
      setState(
        () => _selected = ReportPhotoSelection(bytes: bytes, name: f.name),
      );
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = _date ?? now;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year + 20),
      helpText: 'Tanggal pelaksanaan (WIB)',
    );
    if (!mounted || d == null) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Waktu pelaksanaan (WIB)',
    );
    if (t != null && mounted) {
      setState(
        () => _date = DateTime(d.year, d.month, d.day, t.hour, t.minute),
      );
    }
  }

  String _apiDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:00+07:00';
  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    if (_date == null) {
      setState(() => _error = 'Tanggal pelaksanaan wajib dipilih.');
      return;
    }
    setState(() => _saving = true);
    _error = null;
    _fieldErrors = {};
    final payload = <String, Object?>{
      'id': widget.activity?.id,
      'volunteer_program_id': _programId,
      'title': _title.text.trim(),
      'summary': _summary.text.trim(),
      'content': _content.text.trim(),
      'location': _location.text.trim(),
      'event_date': _apiDate(_date!),
      'image_url': _selected == null ? _image.text.trim() : null,
      'source_name': _source.text.trim(),
      'organizer': _organizer.text.trim(),
      'status': _status,
    };
    try {
      if (widget.activity == null) {
        await widget.client.createActivity(payload, image: _selected);
      } else {
        await widget.client.updateActivity(payload, image: _selected);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (e) {
      if (e.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      if (mounted) {
        setState(() {
          _error = e.message;
          _fieldErrors = e.fieldErrors;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Kegiatan gagal disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String key,
    String field,
    int max, {
    int lines = 1,
  }) => TextFormField(
    key: Key(key),
    controller: c,
    maxLength: max,
    maxLines: lines,
    validator: (v) => _required(v, field, max),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      errorText: _fieldErrors[field],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.activity == null ? 'Tambah Kegiatan' : 'Edit Kegiatan',
      ),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _field(_title, 'Judul', 'activity-admin-title', 'title', 180),
              const SizedBox(height: 10),
              _field(
                _summary,
                'Ringkasan',
                'activity-admin-summary',
                'summary',
                600,
                lines: 3,
              ),
              const SizedBox(height: 10),
              _field(
                _content,
                'Isi dokumentasi kegiatan',
                'activity-admin-content',
                'content',
                60000,
                lines: 8,
              ),
              const SizedBox(height: 10),
              _field(
                _location,
                'Lokasi',
                'activity-admin-location',
                'location',
                240,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('activity-admin-date'),
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_month),
                label: Text(
                  _date == null
                      ? 'Pilih tanggal dan waktu pelaksanaan'
                      : formatActivityDate(
                          DateTime.utc(
                            _date!.year,
                            _date!.month,
                            _date!.day,
                            _date!.hour,
                            _date!.minute,
                          ).subtract(const Duration(hours: 7)),
                        ),
                ),
              ),
              if (_fieldErrors['event_date'] != null)
                Text(_fieldErrors['event_date']!),
              const SizedBox(height: 10),
              _field(
                _source,
                'Sumber',
                'activity-admin-source',
                'source_name',
                180,
              ),
              const SizedBox(height: 10),
              _field(
                _organizer,
                'Penyelenggara (opsional)',
                'activity-admin-organizer',
                'organizer',
                180,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                key: const Key('activity-admin-volunteer-program'),
                initialValue: _programId,
                decoration: const InputDecoration(
                  labelText: 'Program Volunteer terkait (opsional)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Tidak dikaitkan'),
                  ),
                  ..._programs.map(
                    (p) => DropdownMenuItem<String?>(
                      value: p.id,
                      child: Text(p.title, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
                onChanged: _saving || _loadingPrograms
                    ? null
                    : (v) => setState(() => _programId = v),
              ),
              if (_loadingPrograms) const LinearProgressIndicator(),
              const SizedBox(height: 10),
              TextFormField(
                key: const Key('activity-admin-image-url'),
                controller: _image,
                keyboardType: TextInputType.url,
                validator: _imageValidator,
                decoration: InputDecoration(
                  labelText: 'URL gambar langsung (opsional)',
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['image_url'],
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'URL harus langsung menuju gambar. Jika sumber menolak pemuatan di browser, unggah gambar JPEG/PNG/WebP.',
              ),
              const SizedBox(height: 8),
              if (_selected != null)
                Image.memory(_selected!.bytes, height: 150, fit: BoxFit.cover)
              else if (widget.activity?.hasUploadedImage == true &&
                  _image.text.isEmpty)
                Image.network(
                  widget.activity!.imageUrl!,
                  headers: widget.client.authHeaders,
                  height: 150,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Text(
                    'Preview gagal dimuat. Unggah gambar pengganti.',
                  ),
                )
              else if (_image.text.isNotEmpty)
                Image.network(
                  _image.text,
                  height: 150,
                  fit: BoxFit.cover,
                  loadingBuilder: (_, c, p) => p == null
                      ? c
                      : const SizedBox(
                          height: 100,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                  errorBuilder: (_, _, _) => const Text(
                    'Preview gagal dimuat. Periksa URL atau unggah gambar.',
                  ),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('activity-admin-upload'),
                  onPressed: _saving ? null : _chooseImage,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Unggah gambar'),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Status publikasi',
                ),
                items: const [
                  DropdownMenuItem(value: 'draft', child: Text('Draft')),
                  DropdownMenuItem(value: 'published', child: Text('Terbit')),
                ],
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _status = v ?? _status),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, key: const Key('activity-admin-error')),
                ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('activity-admin-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const CircularProgressIndicator()
                    : const Text('Simpan kegiatan'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
