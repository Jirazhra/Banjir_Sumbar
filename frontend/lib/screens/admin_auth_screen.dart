import 'package:flutter/material.dart';

import '../services/admin_auth_client.dart';
import '../theme/app_theme.dart';
import 'admin_reports_screen.dart';
import 'admin_stations_screen.dart';
import 'admin_evacuation_locations_screen.dart';
import 'admin_news_screen.dart';
import 'admin_alerts_screen.dart';
import 'admin_volunteer_screen.dart';
import 'admin_activities_screen.dart';
import 'admin_donations_screen.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key, required this.client});
  final AdminAuthClient client;

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.client.login(email: _email.text, password: _password.text);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => AdminHomeScreen(client: widget.client),
        ),
      );
    } on AdminAuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Login belum dapat diproses. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('admin-login-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Login Admin'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          padding: const EdgeInsets.all(24),
          shrinkWrap: true,
          children: [
            const Icon(
              Icons.admin_panel_settings_outlined,
              size: 64,
              color: AppTheme.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Akses Administrator',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text(
              'Masuk dengan akun yang disiapkan pengelola sistem.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 24),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    key: const Key('admin-email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Email admin',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) => value == null || !value.contains('@')
                        ? 'Masukkan email admin yang valid.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('admin-password'),
                    controller: _password,
                    obscureText: _obscurePassword,
                    autocorrect: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        tooltip: _obscurePassword
                            ? 'Tampilkan password'
                            : 'Sembunyikan password',
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => value == null || value.isEmpty
                        ? 'Password wajib diisi.'
                        : null,
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Text(
                        _error!,
                        key: const Key('admin-login-error'),
                        style: const TextStyle(color: Color(0xFFB3261E)),
                      ),
                    ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('admin-login-submit'),
                      onPressed: _loading ? null : _submit,
                      child: _loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Masuk'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key, required this.client});
  final AdminAuthClient client;

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  AdminProfile? _profile;
  String? _error;
  bool _loading = true;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _verifySession();
  }

  Future<void> _verifySession() async {
    try {
      final profile = await widget.client.currentAdmin();
      if (mounted) {
        setState(() {
          _profile = profile;
          _loading = false;
        });
      }
    } on AdminAuthException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Sesi admin tidak dapat diperiksa.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() {
      _loggingOut = true;
      _error = null;
    });
    try {
      await widget.client.logout();
      if (mounted) {
        Navigator.of(context).popUntil(
          (route) => route.settings.name == '/settings' || route.isFirst,
        );
      }
    } on AdminAuthException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
        setState(() => _loggingOut = false);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Logout gagal. Coba lagi.')),
        );
        setState(() => _loggingOut = false);
      }
    }
  }

  void _reauthenticate() {
    final navigator = Navigator.of(context);
    navigator.popUntil(
      (route) => route.settings.name == '/settings' || route.isFirst,
    );
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => AdminLoginScreen(client: widget.client),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 8,
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Kembali',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Admin'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
        bottom: !_loading && _profile != null
            ? const TabBar(
                isScrollable: true,
                labelColor: Colors.white,
                unselectedLabelColor: Color(0xFFD7E9FF),
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                dividerColor: Colors.transparent,
                labelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                tabs: [
                  Tab(key: Key('admin-tab-reports'), text: 'Laporan'),
                  Tab(key: Key('admin-tab-stations'), text: 'Kelola Pos'),
                  Tab(
                    key: Key('admin-tab-evacuation'),
                    text: 'Kelola Evakuasi',
                  ),
                  Tab(key: Key('admin-tab-news'), text: 'Kelola Berita'),
                  Tab(key: Key('admin-tab-alerts'), text: 'Peringatan'),
                  Tab(
                    key: Key('admin-tab-volunteer'),
                    text: 'Kelola Volunteer',
                  ),
                  Tab(
                    key: Key('admin-tab-activities'),
                    text: 'Kelola Kegiatan',
                  ),
                  Tab(key: Key('admin-tab-donations'), text: 'Kelola Donasi'),
                ],
              )
            : null,
        actions: [
          if (!_loading && _profile != null)
            IconButton(
              key: const Key('admin-logout'),
              tooltip: 'Logout',
              onPressed: _loggingOut ? null : _logout,
              icon: _loggingOut
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.logout),
            ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(
                key: Key('admin-session-loading'),
              ),
            )
          : _profile == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error ?? 'Sesi admin tidak valid.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      key: const Key('admin-return-login'),
                      onPressed: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              AdminLoginScreen(client: widget.client),
                        ),
                      ),
                      child: const Text('Kembali ke login'),
                    ),
                  ],
                ),
              ),
            )
          : TabBarView(
              children: [
                AdminReportsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminStationsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminEvacuationLocationsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminNewsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminAlertsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminVolunteerScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminActivitiesScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
                AdminDonationsScreen(
                  client: widget.client,
                  onSessionExpired: _reauthenticate,
                ),
              ],
            ),
    ),
  );
}
