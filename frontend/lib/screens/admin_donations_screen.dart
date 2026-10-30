import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/donation_campaign.dart';
import '../services/admin_auth_client.dart';
import '../services/report_photo_picker.dart';
import '../theme/app_theme.dart';
import '../utils/currency_format.dart';

class AdminDonationsScreen extends StatefulWidget {
  const AdminDonationsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  @override
  State<AdminDonationsScreen> createState() => _AdminDonationsScreenState();
}

class _AdminDonationsScreenState extends State<AdminDonationsScreen> {
  int _tab = 0;
  bool _loading = true, _expired = false;
  String? _error;
  List<DonationCampaign> _campaigns = const [];
  List<DonationConfirmation> _donations = const [];
  DonationPaymentAccount? _account;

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
      if (_tab == 0) {
        _campaigns = await widget.client.fetchAdminDonationCampaigns();
      } else if (_tab == 1) {
        _donations = await widget.client.fetchDonationConfirmations();
      } else {
        _account = await widget.client.fetchDonationPaymentConfig();
      }
    } on AdminAuthException catch (e) {
      if (!mounted) return;
      _expired = e.statusCode == 401;
      _error = _expired ? 'Sesi admin berakhir. Login kembali.' : e.message;
      if (_expired) widget.onSessionExpired();
    } catch (_) {
      if (mounted) _error = 'Data donasi gagal dimuat. Coba lagi.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _edit([DonationCampaign? campaign]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AdminDonationCampaignForm(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
          campaign: campaign,
        ),
      ),
    );
    if (saved == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          key: Key('admin-donation-tab-$i'),
                          label: Text(
                            ['Kampanye', 'Konfirmasi', 'Rekening'][i],
                          ),
                          selected: _tab == i,
                          onSelected: _loading
                              ? null
                              : (_) {
                                  setState(() => _tab = i);
                                  _load();
                                },
                        ),
                      ),
                  ],
                ),
              ),
            ),
            IconButton.filledTonal(
              key: const Key('admin-donation-refresh'),
              tooltip: 'Muat ulang',
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
            if (_tab == 0)
              IconButton.filled(
                key: const Key('admin-donation-add'),
                tooltip: 'Tambah kampanye',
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
                  key: Key('admin-donation-loading'),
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
            : switch (_tab) {
                0 => _campaignList(),
                1 => _donationList(),
                _ => _accountForm(),
              },
      ),
    ],
  );

  Widget _campaignList() => _campaigns.isEmpty
      ? const Center(
          child: Text(
            'Belum ada kampanye donasi.',
            key: Key('admin-donation-empty'),
          ),
        )
      : ListView.builder(
          key: const Key('admin-donation-campaigns'),
          itemCount: _campaigns.length,
          itemBuilder: (context, i) {
            final campaign = _campaigns[i];
            return Card(
              child: ListTile(
                key: Key('admin-donation-campaign-${campaign.id}'),
                title: Text(campaign.title),
                subtitle: Text(
                  '${campaign.status} · terkumpul ${formatRupiah(campaign.totalCollectedRupiah)}',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _edit(campaign),
              ),
            );
          },
        );

  Widget _donationList() => _donations.isEmpty
      ? const Center(
          child: Text(
            'Belum ada konfirmasi donasi.',
            key: Key('admin-donation-confirmations-empty'),
          ),
        )
      : ListView.builder(
          key: const Key('admin-donation-confirmations'),
          itemCount: _donations.length,
          itemBuilder: (context, i) => _DonationReviewCard(
            client: widget.client,
            item: _donations[i],
            onSessionExpired: widget.onSessionExpired,
            onChanged: _load,
          ),
        );

  Widget _accountForm() => _DonationAccountForm(
    client: widget.client,
    account: _account,
    onSessionExpired: widget.onSessionExpired,
    onSaved: _load,
  );
}

class _DonationReviewCard extends StatefulWidget {
  const _DonationReviewCard({
    required this.client,
    required this.item,
    required this.onSessionExpired,
    required this.onChanged,
  });
  final AdminAuthClient client;
  final DonationConfirmation item;
  final VoidCallback onSessionExpired, onChanged;
  @override
  State<_DonationReviewCard> createState() => _DonationReviewCardState();
}

class _DonationReviewCardState extends State<_DonationReviewCard> {
  bool _busy = false;
  String? _error;

  Future<void> _review(String action) async {
    var reason = '';
    if (action == 'reject') {
      final controller = TextEditingController();
      final result = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Alasan penolakan'),
          content: TextField(
            controller: controller,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Jelaskan alasan penolakan',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (result == null) return;
      reason = result;
    }
    setState(() => _busy = true);
    try {
      await widget.client.reviewDonation(
        id: widget.item.id,
        action: action,
        reason: reason,
      );
      widget.onChanged();
    } on AdminAuthException catch (e) {
      if (e.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Konfirmasi gagal diproses.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final donation = widget.item;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              donation.campaignTitle,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
            ),
            Text(
              '${formatRupiah(donation.amountRupiah)} · ${_donationStatus(donation.status)}',
            ),
            Text('Waktu: ${donation.submittedAt}'),
            Text(
              'Donatur: ${donation.isAnonymous ? 'Anonim' : donation.donorName ?? 'Belum tersedia'}',
            ),
            if (donation.donorContact?.isNotEmpty == true)
              Text('Kontak: ${donation.donorContact}'),
            const SizedBox(height: 8),
            if (donation.proofUrl != null)
              Image.network(
                donation.proofUrl!,
                headers: widget.client.authHeaders,
                height: 200,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    const Text('Bukti transfer gagal dimuat.'),
              ),
            for (final record in donation.history)
              Text(
                '${record['old_status']} → ${record['new_status']}: ${record['reason'] ?? 'tanpa alasan'}',
              ),
            if (donation.status == 'pending')
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton(
                    key: Key('donation-reject-${donation.id}'),
                    onPressed: _busy ? null : () => _review('reject'),
                    child: const Text('Tolak'),
                  ),
                  FilledButton(
                    key: Key('donation-verify-${donation.id}'),
                    onPressed: _busy ? null : () => _review('verify'),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(),
                          )
                        : const Text('Verifikasi'),
                  ),
                ],
              ),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    );
  }
}

String _donationStatus(String status) => switch (status) {
  'pending' => 'Menunggu Verifikasi',
  'verified' => 'Terverifikasi',
  'rejected' => 'Ditolak',
  _ => 'Status belum tersedia',
};

class _DonationAccountForm extends StatefulWidget {
  const _DonationAccountForm({
    required this.client,
    required this.account,
    required this.onSessionExpired,
    required this.onSaved,
  });
  final AdminAuthClient client;
  final DonationPaymentAccount? account;
  final VoidCallback onSessionExpired, onSaved;
  @override
  State<_DonationAccountForm> createState() => _DonationAccountFormState();
}

class _DonationAccountFormState extends State<_DonationAccountForm> {
  final _form = GlobalKey<FormState>();
  late final _bank = TextEditingController(text: widget.account?.bankName);
  late final _name = TextEditingController(text: widget.account?.accountName);
  late final _number = TextEditingController(
    text: widget.account?.accountNumber,
  );
  late final _instructions = TextEditingController(
    text: widget.account?.instructions,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _bank.dispose();
    _name.dispose();
    _number.dispose();
    _instructions.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Wajib diisi.' : null;

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await widget.client.saveDonationPaymentConfig({
        'bank_name': _bank.text.trim(),
        'account_name': _name.text.trim(),
        'account_number': _number.text.trim(),
        'instructions': _instructions.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rekening donasi tersimpan.')),
        );
        widget.onSaved();
      }
    } on AdminAuthException catch (e) {
      if (e.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Rekening donasi gagal disimpan.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 650),
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            const Text(
              'Rekening ini akan ditampilkan pada detail kampanye terbit. Masukkan hanya rekening yang telah dikonfirmasi oleh pengelola.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 16),
            for (final field in <(TextEditingController, String, String)>[
              (_bank, 'Bank', 'admin-donation-bank'),
              (_name, 'Nama pemilik rekening', 'admin-donation-account-name'),
              (_number, 'Nomor rekening', 'admin-donation-account-number'),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  key: Key(field.$3),
                  controller: field.$1,
                  validator: _required,
                  decoration: InputDecoration(
                    labelText: field.$2,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
            TextFormField(
              key: const Key('admin-donation-instructions'),
              controller: _instructions,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Petunjuk transfer (opsional)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null) Text(_error!),
            FilledButton(
              key: const Key('admin-donation-account-save'),
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const CircularProgressIndicator()
                  : const Text('Simpan rekening'),
            ),
          ],
        ),
      ),
    ),
  );
}

class AdminDonationCampaignForm extends StatefulWidget {
  const AdminDonationCampaignForm({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.campaign,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final DonationCampaign? campaign;
  @override
  State<AdminDonationCampaignForm> createState() =>
      _AdminDonationCampaignFormState();
}

class _AdminDonationCampaignFormState extends State<AdminDonationCampaignForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.campaign?.title);
  late final _description = TextEditingController(
    text: widget.campaign?.description,
  );
  late final _location = TextEditingController(text: widget.campaign?.location);
  late final _organizer = TextEditingController(
    text: widget.campaign?.organizer,
  );
  late final _target = TextEditingController(
    text: widget.campaign?.targetRupiah?.toString(),
  );
  late final _image = TextEditingController(
    text: widget.campaign?.hasUploadedImage == true
        ? ''
        : widget.campaign?.imageUrl,
  );
  late DateTime? _start = widget.campaign?.startsAt?.toUtc().add(
    const Duration(hours: 7),
  );
  late DateTime? _end = widget.campaign?.endsAt?.toUtc().add(
    const Duration(hours: 7),
  );
  late String _status = widget.campaign?.status ?? 'draft';
  ReportPhotoSelection? _photo;
  bool _saving = false;
  String? _error;
  Map<String, String> _errors = {};
  final _picker = ImagePicker();

  @override
  void dispose() {
    for (final c in [
      _title,
      _description,
      _location,
      _organizer,
      _target,
      _image,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String field, int max) {
    final s = value?.trim() ?? '';
    if (s.isEmpty) return 'Wajib diisi.';
    if (s.length > max) return 'Maksimal $max karakter.';
    return _errors[field];
  }

  String? _targetValidator(String? value) {
    if (value?.trim().isEmpty ?? true) return null;
    if (!RegExp(r'^[0-9]+$').hasMatch(value!.trim()) ||
        (int.tryParse(value.trim()) ?? 0) <= 0) {
      return 'Target harus rupiah bulat positif.';
    }
    return _errors['target_rupiah'];
  }

  String? _imageValidator(String? value) {
    if (_photo != null || (value?.trim().isEmpty ?? true)) {
      return _errors['image_url'];
    }
    final uri = Uri.tryParse(value!.trim());
    if (uri == null ||
        !uri.isAbsolute ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty) {
      return 'Gunakan URL gambar http/https yang valid.';
    }
    return _errors['image_url'];
  }

  Future<DateTime?> _pick(DateTime? current, String label) async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: current ?? now,
      firstDate: DateTime(now.year - 20),
      lastDate: DateTime(now.year + 20),
      helpText: label,
    );
    if (!mounted || date == null) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current ?? now),
      helpText: 'Waktu WIB',
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String _date(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}T${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:00+07:00';
  Future<void> _choosePhoto() async {
    final f = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (mounted) {
      setState(() => _photo = ReportPhotoSelection(bytes: bytes, name: f.name));
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (_start != null && _end != null && !_end!.isAfter(_start!)) {
      setState(() => _error = 'Akhir periode harus setelah awal periode.');
      return;
    }
    setState(() => _saving = true);
    _errors = {};
    _error = null;
    final payload = <String, Object?>{
      'id': widget.campaign?.id,
      'title': _title.text.trim(),
      'description': _description.text.trim(),
      'location': _location.text.trim(),
      'organizer': _organizer.text.trim(),
      'target_rupiah': _target.text.trim(),
      'starts_at': _date(_start),
      'ends_at': _date(_end),
      'image_url': _photo == null ? _image.text.trim() : null,
      'status': _status,
    };
    try {
      if (widget.campaign == null) {
        await widget.client.createDonationCampaign(payload, image: _photo);
      } else {
        await widget.client.updateDonationCampaign(payload, image: _photo);
      }
      if (mounted) Navigator.pop(context, true);
    } on AdminAuthException catch (e) {
      if (e.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      if (mounted) {
        setState(() {
          _error = e.message;
          _errors = e.fieldErrors;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Kampanye donasi gagal disimpan.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.campaign == null ? 'Tambah Kampanye' : 'Edit Kampanye',
      ),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              TextFormField(
                key: const Key('donation-campaign-title'),
                controller: _title,
                maxLength: 180,
                validator: (v) => _required(v, 'title', 180),
                decoration: InputDecoration(
                  labelText: 'Judul',
                  border: const OutlineInputBorder(),
                  errorText: _errors['title'],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('donation-campaign-description'),
                controller: _description,
                maxLines: 5,
                maxLength: 30000,
                validator: (v) => _required(v, 'description', 30000),
                decoration: InputDecoration(
                  labelText: 'Deskripsi',
                  border: const OutlineInputBorder(),
                  errorText: _errors['description'],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('donation-campaign-location'),
                controller: _location,
                maxLength: 240,
                decoration: InputDecoration(
                  labelText: 'Lokasi (opsional)',
                  border: const OutlineInputBorder(),
                  errorText: _errors['location'],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('donation-campaign-organizer'),
                controller: _organizer,
                maxLength: 180,
                validator: (v) => _required(v, 'organizer', 180),
                decoration: InputDecoration(
                  labelText: 'Penyelenggara',
                  border: const OutlineInputBorder(),
                  errorText: _errors['organizer'],
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('donation-campaign-target'),
                controller: _target,
                keyboardType: TextInputType.number,
                validator: _targetValidator,
                decoration: InputDecoration(
                  labelText: 'Target rupiah (opsional)',
                  prefixText: 'Rp ',
                  border: const OutlineInputBorder(),
                  errorText: _errors['target_rupiah'],
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_start, 'Awal periode');
                  if (d != null) setState(() => _start = d);
                },
                child: Text(
                  _start == null
                      ? 'Atur awal periode'
                      : 'Mulai: ${formatDonationDate(_start)}',
                ),
              ),
              OutlinedButton(
                onPressed: () async {
                  final d = await _pick(_end, 'Akhir periode');
                  if (d != null) setState(() => _end = d);
                },
                child: Text(
                  _end == null
                      ? 'Atur akhir periode'
                      : 'Selesai: ${formatDonationDate(_end)}',
                ),
              ),
              TextFormField(
                key: const Key('donation-campaign-image'),
                controller: _image,
                validator: _imageValidator,
                decoration: InputDecoration(
                  labelText: 'URL gambar langsung (opsional)',
                  border: const OutlineInputBorder(),
                  errorText: _errors['image_url'],
                ),
              ),
              const Text(
                'URL harus langsung menuju file gambar. Jika preview gagal, unggah JPEG/PNG/WebP.',
              ),
              if (_photo != null)
                Image.memory(_photo!.bytes, height: 150, fit: BoxFit.cover)
              else if (_image.text.isNotEmpty)
                Image.network(
                  _image.text,
                  height: 150,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => const Text(
                    'Gambar tidak dapat dimuat. Unggah gambar sebagai alternatif.',
                  ),
                ),
              OutlinedButton.icon(
                key: const Key('donation-campaign-upload'),
                onPressed: _choosePhoto,
                icon: const Icon(Icons.upload_file),
                label: const Text('Unggah gambar'),
              ),
              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  DropdownMenuItem(value: 'draft', child: Text('Draft')),
                  DropdownMenuItem(value: 'published', child: Text('Terbit')),
                  DropdownMenuItem(value: 'closed', child: Text('Ditutup')),
                ],
                onChanged: (v) => setState(() => _status = v ?? _status),
              ),
              if (_error != null)
                Text(_error!, key: const Key('donation-campaign-error')),
              FilledButton(
                key: const Key('donation-campaign-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const CircularProgressIndicator()
                    : const Text('Simpan kampanye'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
