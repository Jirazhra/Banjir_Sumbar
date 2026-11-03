part of 'home_web_screen.dart';

enum _SettingsWebPage { main, contacts, feedback, about }

/// Web presentation of the existing app preferences and account/help actions.
class SettingsWebScreen extends StatefulWidget {
  const SettingsWebScreen({
    super.key,
    this.monitoringStationApiClient,
    this.locationPermissionService,
    this.onNavigate,
  });

  final MonitoringStationApiClient? monitoringStationApiClient;
  final LocationPermissionService? locationPermissionService;
  final ValueChanged<String>? onNavigate;

  @override
  State<SettingsWebScreen> createState() => _SettingsWebScreenState();
}

class _SettingsWebScreenState extends State<SettingsWebScreen> {
  final _searchController = TextEditingController();
  _SettingsWebPage _page = _SettingsWebPage.main;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return;
    final destination = switch (true) {
      _ when value.contains('hujan') || value.contains('curah') =>
        'Curah Hujan',
      _ when value.contains('siaga') || value.contains('peringatan') =>
        'Status Siaga',
      _ when value.contains('stasiun') || value.contains('peta') =>
        'Peta Stasiun',
      _ when value.contains('evakuasi') || value.contains('posko') =>
        'Titik Evakuasi',
      _
          when value.contains('donasi') ||
              value.contains('relawan') ||
              value.contains('volunteer') =>
        'Donasi dan Volunteer',
      _ when value.contains('lapor') => 'Laporan',
      _ when value.contains('berita') || value.contains('kabar') => 'Berita',
      _ when value.contains('kontak') || value.contains('telepon') =>
        'Kontak Penting',
      _ when value.contains('pengaturan') || value.contains('setelan') =>
        'Pengaturan',
      _ => null,
    };
    _searchController.clear();
    if (destination != null) {
      widget.onNavigate?.call(destination);
    } else {
      _message('Menu atau informasi tidak ditemukan.');
    }
  }

  void _message(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  Future<void> _save(
    AppPreferencesController controller,
    AppPreferences next,
  ) async {
    try {
      await controller.update(next);
    } catch (_) {
      if (mounted) _message('Preferensi belum dapat disimpan di perangkat.');
    }
  }

  Future<void> _setAutomaticLocation(
    AppPreferencesController controller,
    bool enabled,
  ) async {
    if (!enabled) {
      await _save(
        controller,
        controller.value.copyWith(automaticLocation: false),
      );
      return;
    }
    try {
      final granted =
          await (widget.locationPermissionService ??
                  const DeviceLocationPermissionService())
              .requestForAutomaticLocation();
      if (!mounted) return;
      if (!granted) {
        await _save(
          controller,
          controller.value.copyWith(automaticLocation: false),
        );
        _message(
          'Lokasi otomatis tidak aktif. Izin/lokasi tidak tersedia; Anda tetap dapat memilih wilayah secara manual.',
        );
        return;
      }
      await _save(
        controller,
        controller.value.copyWith(automaticLocation: true),
      );
      _message(
        'Preferensi lokasi otomatis tersimpan. Penggunaan lokasi per halaman masih mengikuti dukungan fiturnya.',
      );
    } on Object {
      if (!mounted) return;
      await _save(
        controller,
        controller.value.copyWith(automaticLocation: false),
      );
      _message(
        'Lokasi otomatis tidak didukung saat ini. Pilih wilayah utama secara manual.',
      );
    }
  }

  Future<void> _chooseRegion(AppPreferencesController controller) async {
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Pilih Wilayah Utama'),
        children: westSumatraRegions
            .map(
              (region) => ListTile(
                key: Key('primary-region-$region'),
                leading: Icon(
                  region == controller.value.primaryRegion
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: AppTheme.primary,
                ),
                title: Text(region),
                onTap: () => Navigator.pop(dialogContext, region),
              ),
            )
            .toList(),
      ),
    );
    if (selected != null && mounted) {
      await _save(
        controller,
        controller.value.copyWith(primaryRegion: selected),
      );
    }
  }

  Future<void> _chooseTheme(AppPreferencesController controller) async {
    final selected = await showDialog<AppThemePreference>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Tampilan'),
        children: AppThemePreference.values
            .map(
              (theme) => ListTile(
                key: Key('theme-${theme.name}'),
                leading: Icon(
                  theme == controller.value.theme
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: AppTheme.primary,
                ),
                title: Text(theme.label),
                onTap: () => Navigator.pop(dialogContext, theme),
              ),
            )
            .toList(),
      ),
    );
    if (selected != null && mounted) {
      await _save(controller, controller.value.copyWith(theme: selected));
    }
  }

  Future<void> _chooseStations(AppPreferencesController controller) async {
    final saved = await showDialog<List<String>>(
      context: context,
      builder: (_) => _SettingsWebStationsDialog(
        apiClient:
            widget.monitoringStationApiClient ?? MonitoringStationApiClient(),
        selectedIds: controller.value.monitoredStationIds,
      ),
    );
    if (saved != null && mounted) {
      await _save(
        controller,
        controller.value.copyWith(monitoredStationIds: saved),
      );
    }
  }

  Future<void> _openAdmin() async {
    final auth = AdminAuthClient.instance;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/admin'),
        builder: (_) => auth.hasToken
            ? AdminHomeScreen(client: auth)
            : AdminLoginScreen(client: auth),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 900;
      final destinations = _HomeWebScreenState._navigation;
      final footer = _WebFooter(
        keyPrefix: 'settings-web',
        onOpenContacts: () => widget.onNavigate?.call('Kontak Penting'),
      );
      final content = Column(
        children: [
          _WebSearchHeader(
            controller: _searchController,
            compact: compact,
            keyPrefix: 'settings-web',
            hintText: 'Cari menu atau informasi',
            onSearch: _search,
            onMenu: () => showModalBottomSheet<void>(
              context: context,
              builder: (sheetContext) => _WebSidebar(
                destinations: destinations,
                selectedTitle: 'Pengaturan',
                keyPrefix: 'settings-web',
                onSelect: (title) {
                  Navigator.pop(sheetContext);
                  widget.onNavigate?.call(title);
                },
              ),
            ),
          ),
          Expanded(
            child: _pageBody(includeFooter: compact, footer: footer),
          ),
          if (!compact) footer,
        ],
      );
      return Scaffold(
        key: const Key('settings-web-screen'),
        body: Row(
          children: [
            if (!compact)
              SizedBox(
                width: (constraints.maxWidth * .22).clamp(240, 300),
                child: _WebSidebar(
                  destinations: destinations,
                  selectedTitle: 'Pengaturan',
                  keyPrefix: 'settings-web',
                  onSelect: widget.onNavigate ?? (_) {},
                ),
              ),
            Expanded(child: content),
          ],
        ),
      );
    },
  );

  Widget _pageBody({required bool includeFooter, required Widget footer}) {
    final title = switch (_page) {
      _SettingsWebPage.main => 'Pengaturan',
      _SettingsWebPage.contacts => 'Kontak Penting',
      _SettingsWebPage.feedback => 'Saran dan Masukan',
      _SettingsWebPage.about => 'Tentang Aplikasi',
    };
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 18, 28, 12),
          child: Row(
            children: [
              if (_page != _SettingsWebPage.main)
                IconButton(
                  key: const Key('settings-web-back'),
                  tooltip: 'Kembali ke Pengaturan',
                  onPressed: () =>
                      setState(() => _page = _SettingsWebPage.main),
                  icon: const Icon(Icons.arrow_back),
                ),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(fontSize: 30),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (_page) {
            _SettingsWebPage.main =>
              _settingsBody(includeFooter: includeFooter, footer: footer),
            _SettingsWebPage.contacts =>
              _contactsBody(includeFooter: includeFooter, footer: footer),
            _SettingsWebPage.feedback =>
              _feedbackBody(includeFooter: includeFooter, footer: footer),
            _SettingsWebPage.about =>
              _aboutBody(includeFooter: includeFooter, footer: footer),
          },
        ),
      ],
    );
  }

  Widget _settingsBody({required bool includeFooter, required Widget footer}) {
    final controller = AppPreferencesScope.of(context);
    return FutureBuilder<void>(
      future: controller.initialized,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: CircularProgressIndicator(key: Key('settings-web-loading')),
          );
        }
        final preferences = controller.value;
        final dark = Theme.of(context).brightness == Brightness.dark;
        final card = dark
            ? Theme.of(context).colorScheme.surfaceContainerHigh
            : const Color(0xFFE5F1F6);
        return ListView(
          key: const Key('settings-web-list'),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
          children: [
            _settingsGroup('Notifikasi', card, [
              SwitchListTile(
                key: const Key('settings-web-alert-warning'),
                title: const Text('Peringatan status siaga'),
                value: preferences.alertWarning,
                onChanged: (value) => _save(
                  controller,
                  preferences.copyWith(alertWarning: value),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                key: const Key('settings-web-alert-rain'),
                title: const Text('Curah hujan ekstrem'),
                value: preferences.alertExtremeRain,
                onChanged: (value) => _save(
                  controller,
                  preferences.copyWith(alertExtremeRain: value),
                ),
              ),
              const Divider(height: 1),
              _settingsAction(
                key: const Key('settings-web-monitored-stations'),
                title: 'Pos yang dipantau',
                subtitle: preferences.monitoredStationIds.isEmpty
                    ? 'Belum ada pilihan'
                    : '${preferences.monitoredStationIds.length} pos dipilih',
                color: card,
                onTap: () => _chooseStations(controller),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Pilihan disimpan di perangkat. Switch ini menyimpan preferensi; push notification belum tersedia.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            _settingsGroup('Lokasi', card, [
              SwitchListTile(
                key: const Key('settings-web-automatic-location'),
                title: const Text('Gunakan lokasi otomatis'),
                value: preferences.automaticLocation,
                onChanged: (value) => _setAutomaticLocation(controller, value),
              ),
              const Divider(height: 1),
              _settingsAction(
                key: const Key('settings-web-primary-region'),
                title: 'Pilih wilayah utama',
                subtitle: preferences.primaryRegion,
                color: card,
                onTap: () => _chooseRegion(controller),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 14),
                child: Text(
                  'Wilayah manual tetap dapat dipilih jika izin lokasi ditolak atau layanan lokasi tidak tersedia.',
                  style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            _settingsGroup('Preferensi', card, [
              _settingsAction(
                key: const Key('settings-web-theme'),
                title: 'Tampilan',
                subtitle: preferences.theme.label,
                color: card,
                onTap: () => _chooseTheme(controller),
              ),
              const Divider(height: 1),
              _settingsAction(
                key: const Key('settings-web-language'),
                title: 'Bahasa',
                subtitle: 'Indonesia',
                color: card,
                trailing: const Icon(Icons.check, color: AppTheme.primary),
                onTap: () => _message(
                  'Bahasa Indonesia adalah satu-satunya bahasa yang tersedia saat ini.',
                ),
              ),
            ]),
            const SizedBox(height: 20),
            _settingsGroup('Administrator', card, [
              _settingsAction(
                key: const Key('settings-web-admin-login'),
                title: 'Login Administrator',
                subtitle: 'Akses khusus pengelola sistem',
                color: card,
                trailing: const Icon(
                  Icons.admin_panel_settings_outlined,
                  color: AppTheme.primary,
                ),
                onTap: _openAdmin,
              ),
            ]),
            const SizedBox(height: 20),
            _settingsGroup('Bantuan dan info', card, [
              _settingsAction(
                key: const Key('settings-web-contacts'),
                title: 'Kontak penting',
                color: card,
                onTap: () => widget.onNavigate?.call('Kontak Penting'),
              ),
              const Divider(height: 1),
              _settingsAction(
                key: const Key('settings-web-feedback'),
                title: 'Saran dan masukan',
                color: card,
                onTap: () => setState(() => _page = _SettingsWebPage.feedback),
              ),
              const Divider(height: 1),
              _settingsAction(
                key: const Key('settings-web-about'),
                title: 'Tentang aplikasi',
                color: card,
                onTap: () => setState(() => _page = _SettingsWebPage.about),
              ),
            ]),
            if (includeFooter) ...[const SizedBox(height: 12), footer],
          ],
        );
      },
    );
  }

  Widget _settingsGroup(String title, Color color, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8),
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
            Card(
              color: color,
              clipBehavior: Clip.antiAlias,
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: children),
            ),
          ],
        ),
      );

  Widget _settingsAction({
    Key? key,
    required String title,
    String? subtitle,
    required Color color,
    required VoidCallback onTap,
    Widget? trailing,
  }) => ListTile(
    key: key,
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle),
    tileColor: color,
    trailing:
        trailing ?? const Icon(Icons.chevron_right, color: AppTheme.primary),
    onTap: onTap,
  );

  Widget _contactsBody({required bool includeFooter, required Widget footer}) => ListView(
    key: const Key('settings-web-contacts-list'),
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
    children: [
      for (final group in const [
        (title: 'Darurat', value: ImportantContactGroup.emergency),
        (title: 'Email', value: ImportantContactGroup.email),
        (title: 'Media Sosial', value: ImportantContactGroup.social),
      ]) ...[
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            group.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Card(
          color: const Color(0xFFE5F1F6),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (final contact in ImportantContactDirectory.inGroup(
                group.value,
              ))
                ImportantContactTile(contact: contact),
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
      Text(
        ImportantContactDirectory.sourceNote,
        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
      ),
      if (includeFooter) ...[const SizedBox(height: 12), footer],
    ],
  );

  Widget _feedbackBody({required bool includeFooter, required Widget footer}) => ListView(
    key: const Key('settings-web-feedback-view'),
    padding: const EdgeInsets.all(24),
    children: [
      const Text('Formulir ini belum dapat dikirim karena backend belum tersedia.'),
      const SizedBox(height: 12),
      const _SettingsWebFeedbackForm(),
      if (includeFooter) ...[const SizedBox(height: 12), footer],
    ],
  );

  Widget _aboutBody({required bool includeFooter, required Widget footer}) => ListView(
    key: const Key('settings-web-about-view'),
    padding: const EdgeInsets.all(24),
    children: [
      const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sistem Peringatan Dini Banjir Sumatra Barat',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 14),
              Text(
                'Tujuan aplikasi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Mendukung kesiapsiagaan masyarakat melalui informasi cuaca, curah hujan, status siaga, lokasi evakuasi, dan partisipasi masyarakat.',
              ),
              SizedBox(height: 12),
              Text('Cakupan', style: TextStyle(fontWeight: FontWeight.w700)),
              Text('Kabupaten dan kota di Provinsi Sumatra Barat.'),
              SizedBox(height: 12),
              Text(
                'Proyek redesign',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                'Aplikasi ini merupakan proyek redesign antarmuka untuk kebutuhan pembelajaran. Data atau layanan yang belum terintegrasi ditampilkan sebagai simulasi atau keterangan belum tersedia.',
              ),
            ],
          ),
        ),
      ),
      if (includeFooter) ...[const SizedBox(height: 12), footer],
    ],
  );
}

class _SettingsWebFeedbackForm extends StatefulWidget {
  const _SettingsWebFeedbackForm();
  @override
  State<_SettingsWebFeedbackForm> createState() =>
      _SettingsWebFeedbackFormState();
}

class _SettingsWebFeedbackFormState extends State<_SettingsWebFeedbackForm> {
  final _key = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();
  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _key,
    child: Column(
      children: [
        TextFormField(
          key: const Key('settings-web-feedback-subject'),
          controller: _subject,
          decoration: const InputDecoration(
            labelText: 'Judul',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().isEmpty ?? true) ? 'Isi judul saran.' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          key: const Key('settings-web-feedback-message'),
          controller: _message,
          minLines: 4,
          maxLines: 7,
          decoration: const InputDecoration(
            labelText: 'Saran atau masukan',
            border: OutlineInputBorder(),
          ),
          validator: (v) =>
              (v?.trim().isEmpty ?? true) ? 'Isi saran atau masukan.' : null,
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            key: const Key('settings-web-feedback-submit'),
            onPressed: () {
              if (_key.currentState!.validate()) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Saran belum dapat dikirim; layanan server belum tersedia.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Kirim'),
          ),
        ),
      ],
    ),
  );
}

class _SettingsWebStationsDialog extends StatefulWidget {
  const _SettingsWebStationsDialog({
    required this.apiClient,
    required this.selectedIds,
  });
  final MonitoringStationApiClient apiClient;
  final List<String> selectedIds;
  @override
  State<_SettingsWebStationsDialog> createState() =>
      _SettingsWebStationsDialogState();
}

class _SettingsWebStationsDialogState
    extends State<_SettingsWebStationsDialog> {
  late final Set<String> _selected = widget.selectedIds.toSet();
  List<AdminMonitoringStation> _stations = const [];
  bool _loading = true;
  String? _error;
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
      final rows = await widget.apiClient.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = rows
            .where((station) => station.supportsWaterLevel)
            .toList();
        _loading = false;
      });
    } on Object catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Daftar pos belum berhasil dimuat.';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pos yang Dipantau'),
    content: SizedBox(
      width: 460,
      child: _loading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(
                  key: Key('settings-web-stations-loading'),
                ),
              ),
            )
          : _error != null
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba lagi'),
                ),
              ],
            )
          : _stations.isEmpty
          ? const Text('Belum ada pos muka air yang tersedia.')
          : ListView(
              shrinkWrap: true,
              children: _stations
                  .map(
                    (station) => CheckboxListTile(
                      key: Key('settings-web-monitored-${station.id}'),
                      value: _selected.contains(station.id),
                      title: Text('${station.area} · ${station.name}'),
                      subtitle: Text(_settingsStationStatus(station.status)),
                      onChanged: (checked) => setState(() {
                        if (checked ?? false) {
                          _selected.add(station.id);
                        } else {
                          _selected.remove(station.id);
                        }
                      }),
                    ),
                  )
                  .toList(),
            ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Batal'),
      ),
      FilledButton(
        key: const Key('settings-web-save-stations'),
        onPressed: _loading || _error != null
            ? null
            : () => Navigator.pop(context, _selected.toList()),
        child: const Text('Simpan'),
      ),
    ],
  );
}

String _settingsStationStatus(String? status) => switch (status) {
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  'normal' => 'Normal',
  _ => 'Status belum tersedia',
};
