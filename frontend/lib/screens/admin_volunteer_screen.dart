import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:image_picker/image_picker.dart';

import '../models/volunteer_program.dart';
import '../services/admin_auth_client.dart';
import '../services/report_photo_picker.dart';
import '../theme/app_theme.dart';

class AdminVolunteerScreen extends StatefulWidget {
  const AdminVolunteerScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  @override
  State<AdminVolunteerScreen> createState() => _AdminVolunteerScreenState();
}

class _AdminVolunteerScreenState extends State<AdminVolunteerScreen> {
  bool _programsTab = true, _loading = true, _expired = false;
  String? _error;
  List<VolunteerProgram> _programs = const [];
  List<VolunteerRegistration> _registrations = const [];
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_expired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_programsTab) {
        final rows = await widget.client.fetchAdminVolunteerPrograms();
        if (mounted) setState(() => _programs = rows);
      } else {
        final rows = await widget.client.fetchVolunteerRegistrations();
        if (mounted) setState(() => _registrations = rows);
      }
    } on AdminAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
        _expired = e.statusCode == 401;
      });
      if (e.statusCode == 401) widget.onSessionExpired();
      return;
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Data volunteer gagal dimuat. Coba lagi.');
      }
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  Future<void> _edit([VolunteerProgram? program]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminVolunteerProgramForm(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
          program: program,
        ),
      ),
    );
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Program')),
                  ButtonSegment(value: false, label: Text('Pendaftar')),
                ],
                selected: {_programsTab},
                onSelectionChanged: (v) {
                  setState(() => _programsTab = v.first);
                  _load();
                },
              ),
            ),
            IconButton.filledTonal(
              key: const Key('admin-volunteer-refresh'),
              tooltip: 'Muat ulang',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
            if (_programsTab)
              IconButton.filled(
                key: const Key('admin-volunteer-add'),
                tooltip: 'Tambah program',
                onPressed: _loading ? null : () => _edit(),
                icon: const Icon(Icons.add),
              ),
          ],
        ),
      ),
      Expanded(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(
                  key: Key('admin-volunteer-loading'),
                ),
              )
            : _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    if (!_expired)
                      FilledButton(
                        onPressed: _load,
                        child: const Text('Coba lagi'),
                      ),
                  ],
                ),
              )
            : _programsTab
            ? _programList()
            : _registrationList(),
      ),
    ],
  );
  Widget _programList() => _programs.isEmpty
      ? const Center(
          child: Text(
            'Belum ada program volunteer.',
            key: Key('admin-volunteer-empty'),
          ),
        )
      : ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final p in _programs)
              Card(
                key: Key('admin-volunteer-program-${p.id}'),
                child: ListTile(
                  title: Text(
                    p.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${p.location} · ${p.status == 'published' ? 'Terbit' : 'Draft'} · ${p.registrationOpen ? 'Pendaftaran dibuka' : 'Pendaftaran ditutup'}',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _edit(p),
                ),
              ),
          ],
        );
  Widget _registrationList() => _registrations.isEmpty
      ? const Center(
          child: Text(
            'Belum ada pendaftar volunteer.',
            key: Key('admin-volunteer-registrations-empty'),
          ),
        )
      : ListView.builder(
          itemCount: _registrations.length,
          itemBuilder: (context, i) {
            final r = _registrations[i];
            return Card(
              child: ListTile(
                key: Key('admin-volunteer-registration-${r.id}'),
                title: Text(
                  r.fullName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${r.programTitle}\n${r.email} · ${r.whatsapp}\nStatus: ${r.statusLabel}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdminVolunteerRegistrationDetail(
                      client: widget.client,
                      onSessionExpired: widget.onSessionExpired,
                      id: r.id,
                    ),
                  ),
                ),
              ),
            );
          },
        );
}

class AdminVolunteerProgramForm extends StatefulWidget {
  const AdminVolunteerProgramForm({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.program,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final VolunteerProgram? program;
  @override
  State<AdminVolunteerProgramForm> createState() =>
      _AdminVolunteerProgramFormState();
}

class _AdminVolunteerProgramFormState extends State<AdminVolunteerProgramForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.program?.title);
  late final _description = TextEditingController(
    text: widget.program?.description,
  );
  late final _location = TextEditingController(text: widget.program?.location);
  late final _schedule = TextEditingController(text: widget.program?.schedule);
  late final _organizer = TextEditingController(
    text: widget.program?.organizer,
  );
  late final _tasks = TextEditingController(text: widget.program?.tasks);
  late final _requirements = TextEditingController(
    text: widget.program?.requirements,
  );
  late final _image = TextEditingController(
    text: widget.program?.hasUploadedImage == true
        ? ''
        : widget.program?.imageUrl?.toString(),
  );
  late String _status = widget.program?.status ?? 'draft';
  late String _registration = widget.program?.registrationStatus ?? 'closed';
  ReportPhotoSelection? _selected;
  bool _saving = false;
  String? _error;
  Map<String, String> _fieldErrors = {};
  final _picker = ImagePicker();
  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _location,
      _schedule,
      _organizer,
      _tasks,
      _requirements,
      _image,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v, String label, int max) {
    final s = v?.trim() ?? '';
    if (s.isEmpty) return '$label wajib diisi.';
    if (s.length > max) return '$label maksimal $max karakter.';
    return null;
  }

  String? _validImage(String? v) {
    if (_selected != null ||
        (widget.program != null && v?.trim().isEmpty == true)) {
      return null;
    }
    if (v?.trim().isEmpty ?? true) return null;
    final uri = Uri.tryParse(v?.trim() ?? '');
    if (uri == null ||
        !uri.isAbsolute ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty) {
      return 'Gunakan URL gambar http/https yang valid.';
    }
    return null;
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
      setState(() {
        _selected = ReportPhotoSelection(bytes: bytes, name: f.name);
        _image.clear();
      });
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = {};
    });
    final payload = <String, Object?>{
      if (widget.program != null) 'id': widget.program!.id,
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'location': _location.text.trim(),
      'schedule': _schedule.text.trim(),
      'organizer': _organizer.text.trim(),
      'tasks': _tasks.text.trim(),
      'requirements': _requirements.text.trim(),
      'image_url': _selected == null ? _image.text.trim() : null,
      'status': _status,
      'registration_status': _registration,
    };
    try {
      if (widget.program == null) {
        await widget.client.createVolunteerProgram(payload, image: _selected);
      } else {
        await widget.client.updateVolunteerProgram(payload, image: _selected);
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
        setState(() => _error = 'Program gagal disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Widget _field(
    TextEditingController c,
    String label,
    String key,
    int max,
    String field, {
    int lines = 1,
    bool required = true,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => TextFormField(
    key: Key(key),
    controller: c,
    maxLength: max,
    maxLines: lines,
    keyboardType: keyboard,
    validator: validator ?? (v) => required ? _required(v, label, max) : null,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      errorText: _fieldErrors[field],
    ),
  );
  Widget _preview() {
    if (_selected != null) {
      return Image.memory(_selected!.bytes, height: 150, fit: BoxFit.cover);
    }
    final url =
        _image.text.trim().isEmpty && widget.program?.hasUploadedImage == true
        ? widget.program!.imageUrl?.toString() ?? ''
        : _image.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.isAbsolute || uri.host.isEmpty) {
      return const Text('Preview gambar ditampilkan setelah URL diisi.');
    }
    final headers =
        widget.program?.hasUploadedImage == true && _image.text.isEmpty
        ? widget.client.authHeaders
        : const <String, String>{};
    return SizedBox(
      height: 150,
      width: double.infinity,
      child: Image.network(
        url,
        fit: BoxFit.cover,
        headers: headers,
        loadingBuilder: (_, child, p) => p == null
            ? child
            : const Center(child: CircularProgressIndicator()),
        errorBuilder: (_, _, _) => const Center(
          child: Text(
            'Preview gagal dimuat. Sumber mungkin membatasi akses browser. Silakan unggah gambar.',
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.program == null
            ? 'Tambah Program Volunteer'
            : 'Edit Program Volunteer',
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
              _field(_title, 'Judul', 'volunteer-admin-title', 180, 'title'),
              const SizedBox(height: 12),
              _field(
                _description,
                'Deskripsi',
                'volunteer-admin-description',
                5000,
                'description',
                lines: 4,
              ),
              const SizedBox(height: 12),
              _field(
                _location,
                'Lokasi',
                'volunteer-admin-location',
                240,
                'location',
              ),
              const SizedBox(height: 12),
              _field(
                _schedule,
                'Jadwal',
                'volunteer-admin-schedule',
                240,
                'schedule',
              ),
              const SizedBox(height: 12),
              _field(
                _organizer,
                'Penyelenggara (opsional)',
                'volunteer-admin-organizer',
                180,
                'organizer',
                required: false,
              ),
              const SizedBox(height: 12),
              _field(
                _tasks,
                'Tugas relawan',
                'volunteer-admin-tasks',
                3000,
                'tasks',
                lines: 3,
              ),
              const SizedBox(height: 12),
              _field(
                _requirements,
                'Persyaratan',
                'volunteer-admin-requirements',
                3000,
                'requirements',
                lines: 3,
              ),
              const SizedBox(height: 12),
              _field(
                _image,
                'URL gambar langsung (opsional)',
                'volunteer-admin-image',
                2048,
                'image_url',
                validator: _validImage,
                keyboard: TextInputType.url,
              ),
              const SizedBox(height: 6),
              const Text(
                'URL gambar harus mengarah ke file gambar, bukan halaman artikel. Jika preview sumber gagal, unggah gambar JPEG/PNG/WebP.',
              ),
              const SizedBox(height: 8),
              _preview(),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('volunteer-admin-upload'),
                  onPressed: _saving ? null : _chooseImage,
                  icon: const Icon(Icons.upload_file),
                  label: const Text('Unggah gambar'),
                ),
              ),
              const SizedBox(height: 12),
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
              DropdownButtonFormField<String>(
                initialValue: _registration,
                decoration: const InputDecoration(
                  labelText: 'Status pendaftaran',
                ),
                items: const [
                  DropdownMenuItem(value: 'open', child: Text('Dibuka')),
                  DropdownMenuItem(value: 'closed', child: Text('Ditutup')),
                ],
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _registration = v ?? _registration),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!, key: const Key('volunteer-admin-error')),
                ),
              const SizedBox(height: 16),
              FilledButton(
                key: const Key('volunteer-admin-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const CircularProgressIndicator()
                    : const Text('Simpan program'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class AdminVolunteerRegistrationDetail extends StatefulWidget {
  const AdminVolunteerRegistrationDetail({
    super.key,
    required this.client,
    required this.onSessionExpired,
    required this.id,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final String id;
  @override
  State<AdminVolunteerRegistrationDetail> createState() =>
      _AdminVolunteerRegistrationDetailState();
}

class _AdminVolunteerRegistrationDetailState
    extends State<AdminVolunteerRegistrationDetail> {
  VolunteerRegistration? _item;
  String? _error;
  String? _statusError;
  final TextEditingController _reasonController = TextEditingController();
  String? _selectedStatus;
  bool _statusSaving = false;
  bool _loading = true;
  String? _documentLoading;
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
      final item = await widget.client.fetchVolunteerRegistration(widget.id);
      if (mounted) {
        setState(() {
          _item = item;
          _selectedStatus ??= item.status;
        });
      }
    } on AdminAuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
      if (e.statusCode == 401) widget.onSessionExpired();
    } catch (_) {
      if (mounted) setState(() => _error = 'Detail pendaftar gagal dimuat.');
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  List<String> _nextStatuses(String current) => switch (current) {
    'received' => ['reviewing'],
    'reviewing' => ['accepted', 'rejected'],
    'accepted' || 'rejected' => ['reviewing'],
    _ => const [],
  };

  Future<void> _saveStatus() async {
    final item = _item;
    final next = _selectedStatus;
    if (item == null || next == null || next == item.status || _statusSaving) {
      return;
    }
    final finalChange =
        (item.status == 'accepted' || item.status == 'rejected') &&
        next == 'reviewing';
    final reason = _reasonController.text.trim();
    if (finalChange && reason.length < 5) {
      setState(() => _statusError = 'Alasan wajib diisi (minimal 5 karakter).');
      return;
    }
    if (reason.isNotEmpty && reason.length < 5) {
      setState(() => _statusError = 'Alasan minimal 5 karakter.');
      return;
    }
    if (finalChange) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ubah hasil seleksi final?'),
          content: Text(
            'Status ${item.statusLabel} akan dibuka kembali menjadi Sedang ditinjau. Alasan: $reason',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Konfirmasi perubahan'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    setState(() {
      _statusSaving = true;
      _statusError = null;
    });
    try {
      await widget.client.updateVolunteerRegistrationStatus(
        id: item.id,
        status: next,
        reason: reason,
        confirmFinalChange: finalChange,
      );
      final refreshed = await widget.client.fetchVolunteerRegistration(item.id);
      if (mounted) {
        setState(() {
          _item = refreshed;
          _selectedStatus = refreshed.status;
          _reasonController.clear();
        });
      }
    } on AdminAuthException catch (e) {
      if (mounted) setState(() => _statusError = e.message);
      if (e.statusCode == 401) widget.onSessionExpired();
    } catch (_) {
      if (mounted) {
        setState(() => _statusError = 'Status gagal disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _statusSaving = false);
    }
  }

  Future<void> _openDocument(VolunteerRegistrationDocument document) async {
    if (_documentLoading != null) return;
    setState(() => _documentLoading = document.id);
    try {
      final result = await widget.client.fetchVolunteerDocument(document.id);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: SizedBox(
            width: 800,
            height: 680,
            child: Column(
              children: [
                ListTile(
                  title: Text(document.label),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                Expanded(
                  child: result.mimeType == 'application/pdf'
                      ? PdfPreview(
                          build: (_) async => result.bytes,
                          allowPrinting: false,
                          allowSharing: false,
                          canChangeOrientation: false,
                          canChangePageFormat: false,
                          useActions: false,
                        )
                      : InteractiveViewer(
                          child: Image.memory(
                            result.bytes,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Center(
                              child: Text('Pratinjau gambar gagal dibuka.'),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      );
    } on AdminAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
        if (e.statusCode == 401) widget.onSessionExpired();
      }
    } finally {
      if (mounted) setState(() => _documentLoading = null);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detail Pendaftar'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          tooltip: 'Muat ulang',
          onPressed: _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : _item == null
        ? const SizedBox()
        : ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                _item!.fullName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              for (final pair in <String, String>{
                'Program': _item!.programTitle,
                'Email': _item!.email,
                'WhatsApp': _item!.whatsapp,
                'Domisili': _item!.domicile,
                'Tempat lahir': _item!.placeOfBirth.isEmpty
                    ? 'Belum diisi (pendaftar lama)'
                    : _item!.placeOfBirth,
                'Tanggal lahir': _item!.dateOfBirth.isEmpty
                    ? 'Belum diisi (pendaftar lama)'
                    : _item!.dateOfBirth,
                'Media sosial': _item!.socialMedia.isEmpty
                    ? 'Belum diisi (pendaftar lama)'
                    : _item!.socialMedia,
                'Keahlian': _item!.skills.isEmpty
                    ? 'Belum diisi'
                    : _item!.skills,
                'Alasan bergabung': _item!.motivation,
                'Status': _item!.statusLabel,
                'Waktu pendaftaran': _item!.createdAt,
              }.entries)
                ListTile(title: Text(pair.key), subtitle: Text(pair.value)),
              const Divider(),
              Text(
                'Dokumen pendukung',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_item!.documents.isEmpty)
                const ListTile(title: Text('Belum ada dokumen.')),
              for (final document in _item!.documents)
                ListTile(
                  key: Key('admin-volunteer-document-${document.id}'),
                  leading: const Icon(Icons.description_outlined),
                  title: Text(document.label),
                  subtitle: Text(
                    '${document.mimeType} · ${(document.sizeBytes / 1024).ceil()} KiB',
                  ),
                  trailing: _documentLoading == document.id
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : IconButton(
                          tooltip: 'Lihat dokumen',
                          onPressed: _documentLoading == null
                              ? () => _openDocument(document)
                              : null,
                          icon: const Icon(Icons.visibility),
                        ),
                ),
              const Divider(),
              Text(
                'Ubah status',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              DropdownButtonFormField<String>(
                key: const Key('admin-volunteer-status-select'),
                initialValue: _selectedStatus ?? _item!.status,
                decoration: const InputDecoration(
                  labelText: 'Status berikutnya',
                ),
                items: [
                  DropdownMenuItem(
                    value: _item!.status,
                    child: Text(_item!.statusLabel),
                  ),
                  for (final status in _nextStatuses(_item!.status))
                    DropdownMenuItem(
                      value: status,
                      child: Text(volunteerStatusLabel(status)),
                    ),
                ],
                onChanged: _statusSaving
                    ? null
                    : (value) => setState(() {
                        _selectedStatus = value;
                        _statusError = null;
                      }),
              ),
              if (_item!.status == 'accepted' || _item!.status == 'rejected')
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Hasil seleksi final hanya dapat dibuka kembali dengan alasan dan konfirmasi eksplisit.',
                  ),
                ),
              TextField(
                key: const Key('admin-volunteer-status-reason'),
                controller: _reasonController,
                maxLength: 1000,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Alasan (wajib untuk membuka hasil final)',
                ),
                enabled: !_statusSaving,
              ),
              if (_statusError != null)
                Text(
                  _statusError!,
                  key: const Key('admin-volunteer-status-error'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  key: const Key('admin-volunteer-status-save'),
                  onPressed:
                      _statusSaving ||
                          _selectedStatus == null ||
                          _selectedStatus == _item!.status
                      ? null
                      : _saveStatus,
                  child: _statusSaving
                      ? const SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan status'),
                ),
              ),
              const Divider(),
              Text(
                'Riwayat status',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (_item!.statusHistory.isEmpty)
                const ListTile(title: Text('Belum ada perubahan status.')),
              for (final change in _item!.statusHistory)
                ListTile(
                  key: Key('admin-volunteer-history-${change.changedAt}'),
                  title: Text(
                    '${volunteerStatusLabel(change.previousStatus)} → ${volunteerStatusLabel(change.newStatus)}',
                  ),
                  subtitle: Text(
                    'Oleh ${change.adminName} · ${change.changedAt}'
                    '${change.reason == null ? '' : '\nAlasan: ${change.reason}'}',
                  ),
                ),
            ],
          ),
  );
}
