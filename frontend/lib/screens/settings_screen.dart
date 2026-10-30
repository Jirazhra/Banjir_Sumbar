import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../models/app_preferences.dart';
import '../models/admin_monitoring_station.dart';
import '../services/app_preferences_repository.dart';
import '../services/admin_auth_client.dart';
import '../services/monitoring_station_api_client.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import 'contact_screen.dart';
import 'admin_auth_screen.dart';

abstract interface class LocationPermissionService {
  Future<bool> requestForAutomaticLocation();
}

class DeviceLocationPermissionService implements LocationPermissionService {
  const DeviceLocationPermissionService();

  @override
  Future<bool> requestForAutomaticLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) return false;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.locationPermissionService = const DeviceLocationPermissionService(),
    this.monitoringStationApiClient,
  });
  final LocationPermissionService locationPermissionService;
  final MonitoringStationApiClient? monitoringStationApiClient;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const _groupColor = Color(0xFFDDEAF4);

  Future<void> _save(
    AppPreferencesController controller,
    AppPreferences value,
  ) async {
    try {
      await controller.update(value);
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
      final granted = await widget.locationPermissionService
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
    } catch (_) {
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

  void _message(String value) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));

  Future<void> _chooseStations(AppPreferencesController controller) async {
    final saved = await showDialog<List<String>>(
      context: context,
      builder: (_) => _MonitoredStationsDialog(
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

  Future<void> _chooseRegion(AppPreferencesController controller) async {
    final chosen = await showDialog<String>(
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
    if (chosen != null && mounted) {
      await _save(controller, controller.value.copyWith(primaryRegion: chosen));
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

  @override
  Widget build(BuildContext context) {
    final controller = AppPreferencesScope.of(context);
    final settings = controller.value;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = dark
        ? Theme.of(context).colorScheme.surfaceContainerHigh
        : _groupColor;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('settings-back'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text('Pengaturan'),
        centerTitle: true,
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            key: const Key('settings-gear'),
            tooltip: 'Pengaturan',
            icon: const Icon(Icons.settings),
            onPressed: () => SettingsNavigation.open(context),
          ),
        ],
      ),
      body: FutureBuilder<void>(
        future: controller.initialized,
        builder: (context, snapshot) =>
            snapshot.connectionState != ConnectionState.done
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(
                    key: const Key('settings-list'),
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
                    children: [
                      _SettingsGroup(
                        title: 'Notifikasi',
                        color: cardColor,
                        children: [
                          SwitchListTile(
                            key: const Key('setting-alert-warning'),
                            title: const Text('Peringatan status siaga'),
                            value: settings.alertWarning,
                            onChanged: (value) => _save(
                              controller,
                              settings.copyWith(alertWarning: value),
                            ),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            key: const Key('setting-alert-rain'),
                            title: const Text('Curah hujan ekstrem'),
                            value: settings.alertExtremeRain,
                            onChanged: (value) => _save(
                              controller,
                              settings.copyWith(alertExtremeRain: value),
                            ),
                          ),
                          const Divider(height: 1),
                          _SettingsAction(
                            key: const Key('setting-monitored-stations'),
                            title: 'Pos yang Dipantau',
                            subtitle: settings.monitoredStationIds.isEmpty
                                ? 'Belum ada pilihan'
                                : '${settings.monitoredStationIds.length} pos dipilih',
                            color: cardColor,
                            onTap: () => _chooseStations(controller),
                          ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Text(
                              'Pilihan disimpan di perangkat. Notifikasi belum aktif karena layanan pengiriman dan izinnya belum terintegrasi.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _SettingsGroup(
                        title: 'Lokasi',
                        color: cardColor,
                        children: [
                          SwitchListTile(
                            key: const Key('setting-automatic-location'),
                            title: const Text('Gunakan lokasi otomatis'),
                            value: settings.automaticLocation,
                            onChanged: (value) =>
                                _setAutomaticLocation(controller, value),
                          ),
                          const Divider(height: 1),
                          _SettingsAction(
                            key: const Key('setting-primary-region'),
                            title: 'Pilih wilayah utama',
                            subtitle: settings.primaryRegion,
                            color: cardColor,
                            onTap: () => _chooseRegion(controller),
                          ),
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                            child: Text(
                              'Pilihan wilayah manual tetap tersedia jika izin lokasi ditolak atau layanan lokasi tidak tersedia.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _SettingsGroup(
                        title: 'Preferensi',
                        color: cardColor,
                        children: [
                          _SettingsAction(
                            key: const Key('setting-theme'),
                            title: 'Tampilan',
                            subtitle: settings.theme.label,
                            color: cardColor,
                            onTap: () => _chooseTheme(controller),
                          ),
                          const Divider(height: 1),
                          _SettingsAction(
                            key: const Key('setting-language'),
                            title: 'Bahasa',
                            subtitle: 'Indonesia',
                            color: cardColor,
                            trailing: const Icon(
                              Icons.check,
                              color: AppTheme.primary,
                            ),
                            onTap: () => _message(
                              'Bahasa Indonesia adalah satu-satunya bahasa yang tersedia saat ini.',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _SettingsGroup(
                        title: 'Administrator',
                        color: cardColor,
                        children: [
                          _SettingsAction(
                            key: const Key('settings-admin-login'),
                            title: 'Login Administrator',
                            subtitle: 'Akses khusus pengelola sistem',
                            color: cardColor,
                            trailing: const Icon(
                              Icons.admin_panel_settings_outlined,
                              color: AppTheme.primary,
                            ),
                            onTap: () {
                              final auth = AdminAuthClient.instance;
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  settings: const RouteSettings(name: '/admin'),
                                  builder: (_) => auth.hasToken
                                      ? AdminHomeScreen(client: auth)
                                      : AdminLoginScreen(client: auth),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _SettingsGroup(
                        title: 'Bantuan dan info',
                        color: cardColor,
                        children: [
                          _SettingsAction(
                            key: const Key('settings-open-contacts'),
                            title: 'Kontak penting',
                            color: cardColor,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: '/contacts',
                                ),
                                builder: (_) => const ContactScreen(),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _SettingsAction(
                            key: const Key('settings-open-feedback'),
                            title: 'Saran dan masukan',
                            color: cardColor,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(
                                  name: '/feedback',
                                ),
                                builder: (_) => const FeedbackScreen(),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _SettingsAction(
                            key: const Key('settings-open-about'),
                            title: 'Tentang aplikasi',
                            color: cardColor,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                settings: const RouteSettings(name: '/about'),
                                builder: (_) => const AboutAppScreen(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
      ),
      bottomNavigationBar: const AppBottomNavigationBar(),
    );
  }
}

class _MonitoredStationsDialog extends StatefulWidget {
  const _MonitoredStationsDialog({
    required this.apiClient,
    required this.selectedIds,
  });
  final MonitoringStationApiClient apiClient;
  final List<String> selectedIds;

  @override
  State<_MonitoredStationsDialog> createState() =>
      _MonitoredStationsDialogState();
}

class _MonitoredStationsDialogState extends State<_MonitoredStationsDialog> {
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
      final stations = await widget.apiClient.fetchStations();
      if (!mounted) return;
      setState(() {
        _stations = stations
            .where((station) => station.supportsWaterLevel)
            .toList();
        _loading = false;
      });
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Pos yang Dipantau'),
    content: SizedBox(
      width: 420,
      child: _loading
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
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
                      key: Key('monitored-${station.id}'),
                      value: _selected.contains(station.id),
                      title: Text('${station.area} • ${station.name}'),
                      subtitle: Text(_stationStatusLabel(station.status)),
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
        key: const Key('save-monitored-stations'),
        onPressed: _loading || _error != null
            ? null
            : () => Navigator.pop(context, _selected.toList()),
        child: const Text('Simpan'),
      ),
    ],
  );
}

String _stationStatusLabel(String? status) => switch (status) {
  'waspada' => 'Waspada',
  'siaga' => 'Siaga',
  'bahaya' => 'Bahaya',
  'normal' => 'Normal',
  _ => 'Status belum tersedia',
};

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.title,
    required this.color,
    required this.children,
  });
  final String title;
  final Color color;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 9),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      Card(
        color: color,
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: Column(mainAxisSize: MainAxisSize.min, children: children),
      ),
    ],
  );
}

class _SettingsAction extends StatelessWidget {
  const _SettingsAction({
    super.key,
    required this.title,
    required this.color,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing:
        trailing ?? const Icon(Icons.chevron_right, color: AppTheme.primary),
    onTap: onTap,
    tileColor: color,
  );
}

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});
  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  final _formKey = GlobalKey<FormState>();
  final _subject = TextEditingController();
  final _message = TextEditingController();

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('feedback-back'),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Saran dan Masukan'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Formulir ini belum dapat dikirim karena backend belum tersedia.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 16),
        Form(
          key: _formKey,
          child: Column(
            children: [
              TextFormField(
                key: const Key('feedback-subject'),
                controller: _subject,
                decoration: const InputDecoration(
                  labelText: 'Judul',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    (value?.trim().isEmpty ?? true) ? 'Isi judul saran.' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('feedback-message'),
                controller: _message,
                minLines: 4,
                maxLines: 7,
                decoration: const InputDecoration(
                  labelText: 'Saran atau masukan',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? 'Isi saran atau masukan.'
                    : null,
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('feedback-submit'),
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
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
        ),
      ],
    ),
    bottomNavigationBar: const AppBottomNavigationBar(),
  );
}

class AboutAppScreen extends StatelessWidget {
  const AboutAppScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('about-back'),
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Tentang Aplikasi'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        Card(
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
      ],
    ),
    bottomNavigationBar: const AppBottomNavigationBar(),
  );
}
