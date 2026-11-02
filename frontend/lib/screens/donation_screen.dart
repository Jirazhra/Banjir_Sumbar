import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';

import '../models/donation_campaign.dart';
import '../models/activity_document.dart';
import '../models/volunteer_program.dart';
import '../services/donation_service.dart';
import '../services/donation_api_client.dart';
import '../services/report_photo_picker.dart';
import '../services/settings_navigation.dart';
import '../services/volunteer_api_client.dart';
import '../services/activity_api_client.dart';
import '../theme/app_theme.dart';
import '../utils/currency_format.dart';
import 'curah_hujan_screen.dart';

enum _DonationTab { donation, volunteer, activities }

class DonationScreen extends StatefulWidget {
  const DonationScreen({
    super.key,
    this.volunteerClient,
    this.activityClient,
    this.donationClient,
  });
  final VolunteerApiClient? volunteerClient;
  final ActivityApiClient? activityClient;
  final DonationApiClient? donationClient;

  @override
  State<DonationScreen> createState() => _DonationScreenState();
}

class _DonationScreenState extends State<DonationScreen> {
  _DonationTab _tab = _DonationTab.donation;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('donation-back'),
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back),
        onPressed: () => Navigator.of(context).maybePop(),
      ),
      title: const Text('Donasi'),
      centerTitle: true,
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      actions: [
        IconButton(
          key: const Key('donation-settings'),
          tooltip: 'Pengaturan',
          icon: const Icon(Icons.settings),
          onPressed: () => SettingsNavigation.open(context),
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
              child: SegmentedButton<_DonationTab>(
                key: const Key('donation-tabs'),
                segments: const [
                  ButtonSegment(
                    value: _DonationTab.donation,
                    label: Text('Donasi'),
                  ),
                  ButtonSegment(
                    value: _DonationTab.volunteer,
                    label: Text('Volunteer'),
                  ),
                  ButtonSegment(
                    value: _DonationTab.activities,
                    label: Text('Kegiatan'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (value) =>
                    setState(() => _tab = value.first),
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _DonationTab.donation => _DonationHome(
                  apiClient: widget.donationClient ?? DonationApiClient(),
                  onSelect: _openCampaign,
                  onDonate: _openCampaign,
                  onSeeAll: _openAll,
                ),
                _DonationTab.volunteer => _VolunteerHome(
                  apiClient: widget.volunteerClient ?? VolunteerApiClient(),
                ),
                _DonationTab.activities => _ActivitiesHome(
                  apiClient: widget.activityClient ?? ActivityApiClient(),
                  onSelect: (activity) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ActivityDetailScreen(
                        apiClient: widget.activityClient ?? ActivityApiClient(),
                        activityId: activity.id,
                      ),
                    ),
                  ),
                ),
              },
            ),
          ],
        ),
      ),
    ),
    bottomNavigationBar: _DonationNavigationBar(),
  );

  void _openCampaign(DonationCampaign campaign) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DonationCampaignDetailScreen(
        apiClient: widget.donationClient ?? DonationApiClient(),
        campaignId: campaign.id,
      ),
    ),
  );
  void _openAll() => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => DonationCampaignListScreen(
        apiClient: widget.donationClient ?? DonationApiClient(),
        onSelect: _openCampaign,
      ),
    ),
  );
}

class _DonationHome extends StatefulWidget {
  const _DonationHome({
    required this.apiClient,
    required this.onSelect,
    required this.onDonate,
    required this.onSeeAll,
  });
  final DonationApiClient apiClient;
  final ValueChanged<DonationCampaign> onSelect;
  final ValueChanged<DonationCampaign> onDonate;
  final VoidCallback onSeeAll;

  @override
  State<_DonationHome> createState() => _DonationHomeState();
}

class _DonationHomeState extends State<_DonationHome> {
  List<DonationCampaign> _campaigns = const [];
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
      final rows = await widget.apiClient.fetchPublished();
      if (mounted) setState(() => _campaigns = rows);
    } on DonationApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Kampanye donasi gagal dimuat. Coba lagi.');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final campaigns = _campaigns;
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(key: Key('donation-loading')),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _error!,
              key: const Key('donation-error'),
              textAlign: TextAlign.center,
            ),
            FilledButton(
              key: const Key('donation-retry'),
              onPressed: _load,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }
    if (campaigns.isEmpty) {
      return const _DonationDemoHome();
    }
    final featured = campaigns.first;
    final others = campaigns.skip(1).toList();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('donation-home-scroll'),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          _FeaturedCampaign(
            campaign: featured,
            onSelect: () => widget.onSelect(featured),
            onDonate: () => widget.onDonate(featured),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Donasi Lainnya',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
                ),
              ),
              TextButton(
                key: const Key('donation-see-all'),
                onPressed: widget.onSeeAll,
                child: const Text('Lihat Semua â€º'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 236,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: others
                  .map(
                    (campaign) => Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: _CampaignCard(
                        campaign: campaign,
                        onTap: () => widget.onSelect(campaign),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}

// Academic preview only. No donation payment or server records are created.
class _DonationDemoHome extends StatefulWidget {
  const _DonationDemoHome();
  @override
  State<_DonationDemoHome> createState() => _DonationDemoHomeState();
}

class _DonationDemoHomeState extends State<_DonationDemoHome> {
  static const _blue = Color(0xFF1976D2);
  static const _targets = <String, int>{
    'Bantu Warga Terdampak Banjir': 100000000,
    'Bantuan Kebutuhan Pokok': 20000000,
    'Dukungan Pemulihan Warga': 50000000,
  };
  static const _starting = <String, int>{
    'Bantu Warga Terdampak Banjir': 78000000,
    'Bantuan Kebutuhan Pokok': 13000000,
    'Dukungan Pemulihan Warga': 39000000,
  };
  final Map<String, int> _extra = {};

  @override
  void initState() {
    super.initState();
    _loadTotals();
  }

  Future<void> _loadTotals() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      for (final name in _targets.keys) {
        _extra[name] = prefs.getInt('banjir_donation_local_$name') ?? 0;
      }
    });
  }

  int _collected(String name) => (_starting[name] ?? 0) + (_extra[name] ?? 0);
  double _progress(String name) =>
      (_collected(name) / (_targets[name] ?? 1)).clamp(0.0, 1.0);

  Future<void> _recordDonation(String name, int amount) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'banjir_donation_local_$name';
    final updated = (prefs.getInt(key) ?? 0) + amount;
    await prefs.setInt(key, updated);
    if (mounted) setState(() => _extra[name] = updated);
  }

  void _openForm(BuildContext context, String campaign) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PreviewDonationForm(
          campaign: campaign,
          onConfirm: (amount) => _recordDonation(campaign, amount),
        ),
      ),
    );
  }

  void _openDemoDetail(BuildContext context, String campaign) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DemoCampaignDetailScreen(
          campaign: campaign,
          collected: _collected(campaign),
          target: _targets[campaign] ?? 1,
          onContinue: () => _openForm(context, campaign),
        ),
      ),
    );
  }

  void _openCampaigns(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text('Semua Kampanye'),
            backgroundColor: AppTheme.primary,
            foregroundColor: Colors.white,
          ),
          body: ListView(
            children: [
              for (final name in const [
                'Bantu Warga Terdampak Banjir',
                'Bantuan Kebutuhan Pokok',
                'Dukungan Pemulihan Warga',
              ])
                ListTile(
                  title: Text(name),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _openDemoDetail(context, name),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
    key: const Key('donation-home-scroll'),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
    children: [
      Card(
        key: const Key('donation-demo-featured'),
        color: Colors.white,
        elevation: 2,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _DonationDemoBanner(
                imagePath: 'assets/images/donasi_banjir.jpg',
              ),
              const SizedBox(height: 13),
              const Text(
                'Bantu Warga Terdampak Banjir',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kampanye bantuan untuk warga terdampak banjir '
                'di Sumatera Barat, mencakup kebutuhan pangan, air bersih, '
                'obat-obatan, dan perlengkapan darurat.',
                style: TextStyle(height: 1.4),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                child: LinearProgressIndicator(
                  key: const Key('donation-demo-progress'),
                  value: _progress('Bantu Warga Terdampak Banjir'),
                  minHeight: 10,
                  color: _blue,
                  backgroundColor: Color(0xFFFFE57A),
                ),
              ),
              const SizedBox(height: 7),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Terkumpul', style: TextStyle(fontSize: 12)),
                  Text('Target', style: TextStyle(fontSize: 12)),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      formatRupiah(_collected('Bantu Warga Terdampak Banjir')),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const Flexible(
                    child: Text(
                      'Rp100.000.000',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              FilledButton(
                key: const Key('donate-now'),
                onPressed: () =>
                    _openDemoDetail(context, 'Bantu Warga Terdampak Banjir'),
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  minimumSize: const Size.fromHeight(48),
                  shape: const StadiumBorder(),
                ),
                child: const Text('DONASI SEKARANG'),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          const Expanded(
            child: Text(
              'Donasi lainnya',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          TextButton(
            key: const Key('donation-see-all'),
            onPressed: () => _openCampaigns(context),
            child: const Text('Lihat semua ›'),
          ),
        ],
      ),
      const SizedBox(height: 5),
      Row(
        children: [
          Expanded(
            child: _DonationDemoSmallCard(
              title: 'Bantuan Kebutuhan Pokok',
              imagePath: 'assets/images/donasi_kebutuhan_pokok.jpg',
              subtitle: 'Bantuan korban banjir',
              progress: _progress('Bantuan Kebutuhan Pokok'),
              color: const Color(0xFF17659B),
              onTap: () => _openDemoDetail(context, 'Bantuan Kebutuhan Pokok'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _DonationDemoSmallCard(
              title: 'Dukungan Pemulihan Warga',
              imagePath: 'assets/images/donasi_pemulihan_warga.jpg',
              subtitle: 'Bantuan pascabanjir',
              progress: _progress('Dukungan Pemulihan Warga'),
              color: const Color(0xFF3A7985),
              onTap: () => _openDemoDetail(context, 'Dukungan Pemulihan Warga'),
            ),
          ),
        ],
      ),
    ],
  );
}

class _DemoCampaignDetailScreen extends StatelessWidget {
  const _DemoCampaignDetailScreen({
    required this.campaign,
    required this.collected,
    required this.target,
    required this.onContinue,
  });

  final String campaign;
  final int collected;
  final int target;
  final VoidCallback onContinue;

  String get _imagePath => switch (campaign) {
    'Bantuan Kebutuhan Pokok' => 'assets/images/donasi_kebutuhan_pokok.jpg',
    'Dukungan Pemulihan Warga' => 'assets/images/donasi_pemulihan_warga.jpg',
    _ => 'assets/images/donasi_banjir.jpg',
  };

  String get _reason => switch (campaign) {
    'Bantuan Kebutuhan Pokok' =>
      'Banjir dapat menghambat akses keluarga terhadap makanan, air minum, '
          'dan kebutuhan kebersihan sehari-hari. Kampanye ini '
          'menggambarkan dukungan logistik untuk kebutuhan mendesak.',
    'Dukungan Pemulihan Warga' =>
      'Setelah banjir surut, warga mungkin masih perlu membersihkan '
          'rumah, mengganti perlengkapan yang rusak, dan memulihkan '
          'aktivitas sehari-hari. Kampanye ini menggambarkan bantuan pemulihan.',
    _ =>
      'Banjir dapat mengganggu tempat tinggal, akses pangan, air bersih, '
          'dan layanan dasar. Kampanye ini menggambarkan kebutuhan '
          'bantuan darurat bagi warga terdampak di Sumatera Barat.',
  };

  List<String> get _needs => switch (campaign) {
    'Bantuan Kebutuhan Pokok' => [
      'Paket makanan dan bahan pangan',
      'Air minum dan kebutuhan kebersihan',
      'Perlengkapan keluarga terdampak',
    ],
    'Dukungan Pemulihan Warga' => [
      'Peralatan kebersihan pascabanjir',
      'Perlengkapan rumah tangga dasar',
      'Dukungan pemulihan lingkungan',
    ],
    _ => [
      'Makanan dan air bersih',
      'Obat dan kebutuhan kesehatan dasar',
      'Perlengkapan darurat dan kebersihan',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final progress = (collected / target).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Kampanye'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: const _DonationNavigationBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: const Key('donation-demo-detail'),
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: AspectRatio(
                  aspectRatio: 1.9,
                  child: Image.asset(
                    _imagePath,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const ColoredBox(
                      color: Color(0xFFE7EFF7),
                      child: Center(
                        child: Icon(
                          Icons.volunteer_activism_outlined,
                          size: 52,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                campaign,
                key: const Key('donation-demo-detail-title'),
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    color: AppTheme.primary,
                    size: 19,
                  ),
                  SizedBox(width: 5),
                  Text('Sumatera Barat'),
                ],
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 11,
                  color: AppTheme.primary,
                  backgroundColor: const Color(0xFFFFE57A),
                ),
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: _DemoAmount(
                      label: 'Terkumpul',
                      value: formatRupiah(collected),
                    ),
                  ),
                  Expanded(
                    child: _DemoAmount(
                      label: 'Target',
                      value: formatRupiah(target),
                      right: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 23),
              const Text(
                'Mengapa bantuan dibutuhkan?',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(_reason, style: const TextStyle(height: 1.5)),
              const SizedBox(height: 22),
              const Text(
                'Rencana penggunaan bantuan',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 9),
              for (final need in _needs)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppTheme.primary,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(need)),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Card(
                color: const Color(0xFFE8F3FF),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.info_outline, color: AppTheme.primary),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Informasi kampanye',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Informasi penggunaan bantuan dan perkembangan penggalangan dana dapat dilihat pada halaman kampanye.',
                        style: TextStyle(height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const Key('donation-demo-detail-continue'),
                onPressed: onContinue,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                child: const Text('LANJUT KE FORM DONASI'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoAmount extends StatelessWidget {
  const _DemoAmount({
    required this.label,
    required this.value,
    this.right = false,
  });
  final String label;
  final String value;
  final bool right;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: right
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
      ),
    ],
  );
}

class _DonationDemoBanner extends StatelessWidget {
  const _DonationDemoBanner({required this.imagePath});
  final String imagePath;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: SizedBox(
      height: 190,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            imagePath,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFF17659B),
              child: Center(
                child: Icon(
                  Icons.flood_outlined,
                  size: 68,
                  color: Colors.white70,
                ),
              ),
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0xD9002748), Color(0x15002748)],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'INDONESIA SIAGA',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  'PEDULI BANJIR\nSUMATERA BARAT',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                    height: 1.15,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'BERSAMA PEDULI SESAMA',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _DonationDemoSmallCard extends StatelessWidget {
  const _DonationDemoSmallCard({
    required this.title,
    required this.imagePath,
    required this.subtitle,
    required this.progress,
    required this.color,
    required this.onTap,
  });
  final String title;
  final String imagePath;
  final String subtitle;
  final double progress;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 112,
            width: double.infinity,
            child: Image.asset(
              imagePath,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: color,
                child: const Center(
                  child: Icon(
                    Icons.volunteer_activism_outlined,
                    size: 44,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    color: const Color(0xFF1976D2),
                    backgroundColor: const Color(0xFFFFE57A),
                  ),
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${(progress * 100).round()}%',
                    style: const TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _PreviewDonationForm extends StatefulWidget {
  const _PreviewDonationForm({required this.campaign, required this.onConfirm});
  final String campaign;
  final Future<void> Function(int) onConfirm;
  @override
  State<_PreviewDonationForm> createState() => _PreviewDonationFormState();
}

class _PreviewDonationFormState extends State<_PreviewDonationForm> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController(text: '20000');
  final _name = TextEditingController();
  final _contact = TextEditingController();
  int? _preset = 20000;
  bool _anonymous = false;

  @override
  void dispose() {
    _amount.dispose();
    _name.dispose();
    _contact.dispose();
    super.dispose();
  }

  void _continue() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _PreviewDonationSummary(
          campaign: widget.campaign,
          amount: int.parse(_amount.text),
          name: _anonymous ? 'Donatur anonim' : _name.text.trim(),
          contact: _contact.text.trim(),
          onConfirm: widget.onConfirm,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Form Donasi'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBar: const _DonationNavigationBar(),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                color: Colors.white,
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.campaign,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Sumatera Barat',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'Pilih nominal donasi',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (final value in const [20000, 50000, 100000, 250000])
                    ChoiceChip(
                      label: Text(formatRupiah(value)),
                      selected: _preset == value,
                      onSelected: (_) => setState(() {
                        _preset = value;
                        _amount.text = '$value';
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              TextFormField(
                key: const Key('preview-donation-amount'),
                controller: _amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Nominal lainnya (Rp)',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => (int.tryParse(value ?? '') ?? 0) <= 0
                    ? 'Masukkan nominal berupa angka positif.'
                    : null,
                onChanged: (value) =>
                    setState(() => _preset = int.tryParse(value)),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('preview-donation-name'),
                controller: _name,
                enabled: !_anonymous,
                decoration: const InputDecoration(
                  labelText: 'Nama donatur',
                  border: OutlineInputBorder(),
                ),
                validator: (value) =>
                    !_anonymous && (value?.trim().isEmpty ?? true)
                    ? 'Isi nama atau pilih donasi anonim.'
                    : null,
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Donasi sebagai anonim'),
                value: _anonymous,
                onChanged: (value) =>
                    setState(() => _anonymous = value ?? false),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('preview-donation-contact'),
                controller: _contact,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ],
                validator: (value) =>
                    (value != null &&
                        value.isNotEmpty &&
                        (value.length < 9 || value.length > 15))
                    ? 'Nomor kontak harus 9–15 digit.'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Nomor WhatsApp (opsional)',
                  hintText: 'Contoh: 081234567890',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Formulir ini menampilkan pratinjau alur donasi. Tidak ada pembayaran atau pengiriman data yang diproses.',
                style: TextStyle(color: AppTheme.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('preview-donation-continue'),
                onPressed: _continue,
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.primary,
                  minimumSize: const Size.fromHeight(52),
                  shape: const StadiumBorder(),
                ),
                child: const Text('Lanjutkan'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _PreviewDonationSummary extends StatelessWidget {
  const _PreviewDonationSummary({
    required this.campaign,
    required this.amount,
    required this.name,
    required this.contact,
    required this.onConfirm,
  });
  final String campaign;
  final int amount;
  final String name;
  final String contact;
  final Future<void> Function(int) onConfirm;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Ringkasan Donasi'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBar: const _DonationNavigationBar(),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: Colors.white,
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          color: AppTheme.primary,
                          size: 30,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Ringkasan Donasi',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 28),
                    _SummaryLine(label: 'Kampanye', value: campaign),
                    const _SummaryLine(
                      label: 'Wilayah',
                      value: 'Sumatera Barat',
                    ),
                    _SummaryLine(label: 'Nama', value: name),
                    _SummaryLine(
                      label: 'Kontak',
                      value: contact.isEmpty ? '-' : contact,
                    ),
                    _SummaryLine(label: 'Nominal', value: formatRupiah(amount)),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE8F3FF),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          const Text(
                            'Total kontribusi',
                            style: TextStyle(color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            formatRupiah(amount),
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Konfirmasi ini hanya mencatat kontribusi pada progres lokal aplikasi. Tidak ada transfer uang atau pembayaran yang diproses.',
              style: TextStyle(color: AppTheme.textSecondary, height: 1.5),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const Key('preview-donation-confirm'),
              onPressed: () async {
                await onConfirm(amount);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Kontribusi tercatat pada progres lokal.'),
                    ),
                  );
                  final navigator = Navigator.of(context);
                  navigator.pop(); // Ringkasan
                  navigator.pop(); // Form
                  navigator.pop(); // Detail kampanye
                }
              },
              icon: const Icon(Icons.check_circle_outline),
              label: const Text('Konfirmasi Kontribusi'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
                backgroundColor: AppTheme.primary,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Kembali ke Beranda'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _FeaturedCampaign extends StatelessWidget {
  const _FeaturedCampaign({
    required this.campaign,
    required this.onSelect,
    required this.onDonate,
  });
  final DonationCampaign campaign;
  final VoidCallback onSelect;
  final VoidCallback onDonate;

  @override
  Widget build(BuildContext context) => Card(
    key: Key('featured-campaign-${campaign.id}'),
    margin: EdgeInsets.zero,
    elevation: 3,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onSelect,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: AspectRatio(
                aspectRatio: 2.1,
                child: _SourcePhoto(
                  url: campaign.imageUrl,
                  label: campaign.title,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 13, 6, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campaign.title,
                    key: const Key('featured-campaign-title'),
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    campaign.description,
                    style: const TextStyle(height: 1.4),
                  ),
                  const SizedBox(height: 15),
                  _CampaignProgress(campaign: campaign),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      key: const Key('donate-now'),
                      onPressed: onDonate,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('DONASI SEKARANG'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 5),
          ],
        ),
      ),
    ),
  );
}

class _CampaignProgress extends StatelessWidget {
  const _CampaignProgress({required this.campaign, this.compact = false});
  final DonationCampaign campaign;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final percent = campaign.percentage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (campaign.progress != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: LinearProgressIndicator(
              key: Key('campaign-progress-${campaign.id}'),
              value: campaign.progress,
              minHeight: compact ? 8 : 11,
              color: const Color(0xFF398EDC),
              backgroundColor: const Color(0xFFFFF17A),
            ),
          ),
          const SizedBox(height: 6),
        ],
        if (compact)
          Row(
            children: [
              Expanded(
                child: Text(
                  '${formatRupiah(campaign.totalCollectedRupiah)} terkumpul',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (percent != null)
                Text(
                  '${percent.round()}%',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          )
        else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Terkumpul'),
                    Text(
                      formatRupiah(campaign.totalCollectedRupiah),
                      key: Key('campaign-collected-${campaign.id}'),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Target'),
                  Text(
                    campaign.targetRupiah == null
                        ? 'Belum ditentukan'
                        : formatRupiah(campaign.targetRupiah!),
                    key: Key('campaign-target-${campaign.id}'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ],
              ),
            ],
          ),
        if (!compact && percent != null)
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '${percent.round()}% dari target',
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

class _CampaignCard extends StatelessWidget {
  const _CampaignCard({required this.campaign, required this.onTap});
  final DonationCampaign campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 205,
    child: Card(
      key: Key('campaign-card-${campaign.id}'),
      clipBehavior: Clip.antiAlias,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 132,
              width: double.infinity,
              child: _SourcePhoto(
                url: campaign.imageUrl,
                label: campaign.title,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
              child: Text(
                campaign.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: _CampaignProgress(campaign: campaign, compact: true),
            ),
          ],
        ),
      ),
    ),
  );
}

class DonationCampaignListScreen extends StatefulWidget {
  const DonationCampaignListScreen({
    super.key,
    required this.apiClient,
    required this.onSelect,
  });
  final DonationApiClient apiClient;
  final ValueChanged<DonationCampaign> onSelect;
  @override
  State<DonationCampaignListScreen> createState() =>
      _DonationCampaignListScreenState();
}

class _DonationCampaignListScreenState
    extends State<DonationCampaignListScreen> {
  bool _loading = true;
  String? _error;
  List<DonationCampaign> _campaigns = const [];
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
      final r = await widget.apiClient.fetchPublished();
      if (mounted) setState(() => _campaigns = r);
    } on DonationApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Kampanye gagal dimuat. Coba lagi.');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('campaign-list-back'),
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Semua Kampanye'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(key: Key('campaign-list-loading')),
          )
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error!,
                  key: const Key('campaign-list-error'),
                  textAlign: TextAlign.center,
                ),
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : _campaigns.isEmpty
        ? const Center(
            child: Text(
              'Belum ada kampanye donasi yang diterbitkan.',
              key: Key('campaign-list-empty'),
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView.builder(
              key: const Key('campaign-list'),
              padding: const EdgeInsets.all(16),
              itemCount: _campaigns.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CampaignListTile(
                  campaign: _campaigns[i],
                  onTap: () => widget.onSelect(_campaigns[i]),
                ),
              ),
            ),
          ),
    bottomNavigationBar: _DonationNavigationBar(),
  );
}

class _CampaignListTile extends StatelessWidget {
  const _CampaignListTile({required this.campaign, required this.onTap});
  final DonationCampaign campaign;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: Key('campaign-list-item-${campaign.id}'),
      onTap: onTap,
      child: Row(
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: _SourcePhoto(url: campaign.imageUrl, label: campaign.title),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    campaign.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    campaign.location.isEmpty
                        ? 'Lokasi belum tersedia'
                        : campaign.location,
                    style: const TextStyle(color: AppTheme.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  _CampaignProgress(campaign: campaign, compact: true),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: Icon(Icons.chevron_right),
          ),
        ],
      ),
    ),
  );
}

class DonationCampaignDetailScreen extends StatefulWidget {
  const DonationCampaignDetailScreen({
    super.key,
    required this.apiClient,
    required this.campaignId,
  });
  final DonationApiClient apiClient;
  final String campaignId;
  @override
  State<DonationCampaignDetailScreen> createState() =>
      _DonationCampaignDetailScreenState();
}

class _DonationCampaignDetailScreenState
    extends State<DonationCampaignDetailScreen> {
  bool _loading = true;
  String? _error;
  DonationCampaignDetail? _detail;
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
      final result = await widget.apiClient.fetchDetail(widget.campaignId);
      if (mounted) setState(() => _detail = result);
    } on DonationApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Detail kampanye gagal dimuat. Coba lagi.');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('campaign-detail-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Detail Kampanye'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              key: Key('campaign-detail-loading'),
            ),
          )
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, key: const Key('campaign-detail-error')),
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : _detail == null
        ? const SizedBox.shrink()
        : _body(context, _detail!),
    bottomNavigationBar: _DonationNavigationBar(),
  );
  Widget _body(BuildContext context, DonationCampaignDetail detail) {
    final c = detail.campaign;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (c.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AspectRatio(
                  aspectRatio: 1.9,
                  child: _SourcePhoto(url: c.imageUrl, label: c.title),
                ),
              ),
            const SizedBox(height: 14),
            Text(
              c.title,
              key: const Key('campaign-detail-title'),
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              c.location.isEmpty ? 'Lokasi belum tersedia' : c.location,
              style: const TextStyle(color: AppTheme.textSecondary),
            ),
            const SizedBox(height: 12),
            Text(c.description, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 12),
            _SummaryLine(label: 'Penyelenggara', value: c.organizer),
            _SummaryLine(
              label: 'Periode',
              value:
                  '${formatDonationDate(c.startsAt)} – ${formatDonationDate(c.endsAt)}',
            ),
            _CampaignProgress(campaign: c),
            const SizedBox(height: 14),
            if (detail.paymentAccount == null)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Rekening tujuan belum dikonfigurasi oleh admin. Konfirmasi transfer belum tersedia.',
                  ),
                ),
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transfer manual',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text('Bank: ${detail.paymentAccount!.bankName}'),
                      Text(
                        'Nomor rekening: ${detail.paymentAccount!.accountNumber}',
                      ),
                      Text('Atas nama: ${detail.paymentAccount!.accountName}'),
                      if (detail.paymentAccount!.instructions.isNotEmpty)
                        Text(detail.paymentAccount!.instructions),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('campaign-detail-donate'),
              onPressed: detail.paymentAccount == null
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => DonationFormScreen(
                          apiClient: widget.apiClient,
                          campaign: c,
                          paymentAccount: detail.paymentAccount!,
                        ),
                      ),
                    ),
              child: const Text('Donasi Sekarang'),
            ),
          ],
        ),
      ),
    );
  }
}

class ActivityDetailScreen extends StatefulWidget {
  const ActivityDetailScreen({
    super.key,
    required this.apiClient,
    required this.activityId,
  });
  final ActivityApiClient apiClient;
  final String activityId;
  @override
  State<ActivityDetailScreen> createState() => _ActivityDetailScreenState();
}

class _ActivityDetailScreenState extends State<ActivityDetailScreen> {
  ActivityDocument? _activity;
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
      final item = await widget.apiClient.fetchDetail(widget.activityId);
      if (mounted) setState(() => _activity = item);
    } on ActivityApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Detail kegiatan gagal dimuat. Coba lagi.');
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('activity-detail-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Detail Kegiatan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: _loading
        ? const Center(
            child: CircularProgressIndicator(
              key: Key('activity-detail-loading'),
            ),
          )
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!, key: const Key('activity-detail-error')),
                FilledButton(
                  key: const Key('activity-detail-retry'),
                  onPressed: _load,
                  child: const Text('Coba lagi'),
                ),
              ],
            ),
          )
        : _activity == null
        ? const SizedBox.shrink()
        : Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_activity!.imageUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(22),
                      child: AspectRatio(
                        aspectRatio: 1.9,
                        child: _SourcePhoto(
                          url: _activity!.imageUrl!,
                          label: _activity!.title,
                        ),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    _activity!.title,
                    key: const Key('activity-detail-title'),
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  _SummaryLine(
                    label: 'Tanggal',
                    value: formatActivityDate(_activity!.eventDate),
                  ),
                  _SummaryLine(label: 'Lokasi', value: _activity!.location),
                  _SummaryLine(
                    label: 'Penyelenggara',
                    value: _activity!.organizer.isEmpty
                        ? 'Belum tersedia'
                        : _activity!.organizer,
                  ),
                  _SummaryLine(label: 'Sumber', value: _activity!.sourceName),
                  const SizedBox(height: 12),
                  Text(_activity!.content, style: const TextStyle(height: 1.5)),
                ],
              ),
            ),
          ),
    bottomNavigationBar: _DonationNavigationBar(),
  );
}

class _SourcePhoto extends StatelessWidget {
  const _SourcePhoto({required this.url, required this.label});
  final String? url;
  final String label;
  @override
  Widget build(BuildContext context) => url == null
      ? const ColoredBox(
          color: Color(0xFFE7EFF7),
          child: Center(
            child: Icon(
              Icons.photo_outlined,
              size: 34,
              color: AppTheme.primary,
            ),
          ),
        )
      : Image.network(
          url!,
          fit: BoxFit.cover,
          semanticLabel: label,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const ColoredBox(
                  color: Color(0xFFE7EFF7),
                  child: Center(
                    child: Icon(
                      Icons.photo_outlined,
                      size: 34,
                      color: AppTheme.primary,
                    ),
                  ),
                ),
          errorBuilder: (_, _, _) => const ColoredBox(
            color: Color(0xFFE7EFF7),
            child: Center(
              child: Text(
                'Foto tidak dapat dimuat',
                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
            ),
          ),
        );
}

class DonationFormScreen extends StatefulWidget {
  const DonationFormScreen({
    super.key,
    required this.apiClient,
    required this.campaign,
    required this.paymentAccount,
  });
  final DonationApiClient apiClient;
  final DonationCampaign campaign;
  final DonationPaymentAccount paymentAccount;
  @override
  State<DonationFormScreen> createState() => _DonationFormScreenState();
}

class _DonationFormScreenState extends State<DonationFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _picker = ImagePicker();
  int? _selectedPreset;
  bool _anonymous = false, _sending = false;
  ReportPhotoSelection? _proof;
  String? _error;
  Map<String, String> _fieldErrors = {};
  @override
  void dispose() {
    _amountController.dispose();
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _chooseProof() async {
    final f = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1800,
      imageQuality: 88,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (mounted) {
      setState(() => _proof = ReportPhotoSelection(bytes: bytes, name: f.name));
    }
  }

  Future<void> _submit() async {
    if (_sending || !(_formKey.currentState?.validate() ?? false)) return;
    if (_proof == null) {
      setState(
        () => _fieldErrors = {'proof': 'Bukti transfer wajib diunggah.'},
      );
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _fieldErrors = {};
    });
    final amount = DonationService.parsePositiveRupiah(_amountController.text)!;
    try {
      final id = await widget.apiClient.submit(
        campaignId: widget.campaign.id,
        amountRupiah: amount,
        donorName: _anonymous ? '' : _nameController.text.trim(),
        donorContact: _contactController.text.trim(),
        anonymous: _anonymous,
        proof: _proof!,
      );
      if (mounted) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => DonationConfirmationScreen(
              donationId: id,
              campaign: widget.campaign,
              amountRupiah: amount,
            ),
          ),
        );
      }
    } on DonationApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _fieldErrors = e.fieldErrors;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Konfirmasi donasi gagal dikirim. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('donation-form-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Form Donasi'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                child: ListTile(
                  title: Text(
                    widget.campaign.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    widget.campaign.location.isEmpty
                        ? 'Lokasi belum tersedia'
                        : widget.campaign.location,
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Transfer ke rekening resmi kampanye',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(widget.paymentAccount.bankName),
                      Text(
                        'No. rekening: ${widget.paymentAccount.accountNumber}',
                      ),
                      Text('Atas nama: ${widget.paymentAccount.accountName}'),
                      if (widget.paymentAccount.instructions.isNotEmpty)
                        Text(widget.paymentAccount.instructions),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Pilih nominal donasi',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [20000, 50000, 100000, 250000]
                    .map(
                      (amount) => ChoiceChip(
                        key: Key('donation-preset-$amount'),
                        label: Text(formatRupiah(amount)),
                        selected: _selectedPreset == amount,
                        onSelected: _sending
                            ? null
                            : (_) {
                                setState(() => _selectedPreset = amount);
                                _amountController.text = amount.toString();
                              },
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('donation-amount'),
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                validator: (v) =>
                    DonationService.parsePositiveRupiah(v ?? '') == null
                    ? 'Masukkan nominal rupiah bulat positif.'
                    : _fieldErrors['amount_rupiah'],
                decoration: InputDecoration(
                  labelText: 'Nominal (Rp)',
                  prefixText: 'Rp ',
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['amount_rupiah'],
                ),
                onChanged: (v) =>
                    setState(() => _selectedPreset = int.tryParse(v)),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('donation-donor-name'),
                controller: _nameController,
                enabled: !_anonymous,
                validator: (v) => !_anonymous && (v == null || v.trim().isEmpty)
                    ? 'Nama donatur perlu diisi atau pilih anonim.'
                    : _fieldErrors['donor_name'],
                decoration: InputDecoration(
                  labelText: 'Nama donatur',
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['donor_name'],
                ),
              ),
              CheckboxListTile(
                key: const Key('donation-anonymous'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Donasi sebagai anonim'),
                value: _anonymous,
                onChanged: _sending
                    ? null
                    : (v) => setState(() => _anonymous = v ?? false),
              ),
              TextFormField(
                key: const Key('donation-contact'),
                controller: _contactController,
                keyboardType: TextInputType.emailAddress,
                validator: (v) => _fieldErrors['donor_contact'],
                decoration: InputDecoration(
                  labelText: 'Kontak (opsional)',
                  hintText: 'Nomor telepon atau email',
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['donor_contact'],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Unggah bukti transfer. Konfirmasi akan ditinjau admin sebelum dicatat sebagai donasi terverifikasi.',
                style: TextStyle(height: 1.4),
              ),
              if (_proof != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Image.memory(
                    _proof!.bytes,
                    height: 180,
                    fit: BoxFit.contain,
                  ),
                ),
              OutlinedButton.icon(
                key: const Key('donation-proof-upload'),
                onPressed: _sending ? null : _chooseProof,
                icon: const Icon(Icons.upload_file),
                label: Text(
                  _proof == null
                      ? 'Pilih bukti transfer'
                      : 'Ganti bukti transfer',
                ),
              ),
              if (_fieldErrors['proof'] != null)
                Text(
                  _fieldErrors['proof']!,
                  style: const TextStyle(color: Colors.red),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    key: const Key('donation-submit-error'),
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('donation-next'),
                onPressed: _sending ? null : _submit,
                child: _sending
                    ? const CircularProgressIndicator()
                    : const Text('Kirim Konfirmasi'),
              ),
            ],
          ),
        ),
      ),
    ),
    bottomNavigationBar: _DonationNavigationBar(),
  );
}

class DonationConfirmationScreen extends StatelessWidget {
  const DonationConfirmationScreen({
    super.key,
    required this.donationId,
    required this.campaign,
    required this.amountRupiah,
  });
  final String donationId;
  final DonationCampaign campaign;
  final int amountRupiah;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('donation-confirm-back'),
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Konfirmasi Donasi'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Konfirmasi terkirim',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Divider(height: 24),
                    _SummaryLine(label: 'ID konfirmasi', value: donationId),
                    _SummaryLine(label: 'Kampanye', value: campaign.title),
                    _SummaryLine(
                      label: 'Nominal',
                      value: formatRupiah(amountRupiah),
                    ),
                    _SummaryLine(label: 'Status', value: 'Menunggu Verifikasi'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Konfirmasi transfer telah diterima dan akan diperiksa admin. Ini bukan bukti bahwa pembayaran berhasil.',
              key: Key('donation-submitted'),
              style: TextStyle(height: 1.5),
            ),
            const SizedBox(height: 18),
            OutlinedButton(
              key: const Key('donation-confirm-done'),
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              child: const Text('Kembali ke Beranda'),
            ),
          ],
        ),
      ),
    ),
    bottomNavigationBar: _DonationNavigationBar(),
  );
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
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

class _VolunteerHome extends StatelessWidget {
  const _VolunteerHome({required this.apiClient});
  final VolunteerApiClient apiClient;

  @override
  Widget build(BuildContext context) => Column(
    key: const Key('volunteer-program-list'),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Program Volunteer',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF1C2C40),
            ),
          ),
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
          children: [
            for (var i = 0; i < _volunteerPrograms.length; i++)
              _VolunteerLocalCard(index: i),
          ],
        ),
      ),
    ],
  );
}

class _VolunteerLocalProgram {
  const _VolunteerLocalProgram(
    this.title,
    this.location,
    this.schedule,
    this.organizer,
    this.description,
    this.tasks,
    this.requirements,
    this.image,
  );
  final String title,
      location,
      schedule,
      organizer,
      description,
      tasks,
      requirements,
      image;
}

const _volunteerPrograms = <_VolunteerLocalProgram>[
  _VolunteerLocalProgram(
    'Pemulihan Lingkungan Pascabanjir',
    'Kabupaten Padang Pariaman',
    '21–22 November 2026',
    'Tim Relawan Banjir Sumbar',
    'Bergabung bersama relawan dan warga untuk memulihkan lingkungan setelah banjir. Kegiatan berfokus pada kebersihan lingkungan dan fasilitas bersama.',
    'Membersihkan area terdampak, memilah perlengkapan kebersihan, serta membantu warga menata kembali fasilitas umum.',
    'Sehat untuk kegiatan lapangan, bersedia bekerja sama dalam tim, dan membawa perlengkapan pribadi.',
    'assets/images/volunteer_pascabanjir.jpg',
  ),
  _VolunteerLocalProgram(
    'Distribusi Bantuan untuk Warga',
    'Kota Padang, Sumatera Barat',
    '28–29 November 2026',
    'Tim Relawan Banjir Sumbar',
    'Ikut membantu penyaluran kebutuhan pokok dan perlengkapan penting kepada warga yang terdampak banjir.',
    'Mendata paket bantuan, mengemas kebutuhan pokok, membantu proses distribusi, dan berkoordinasi dengan tim lapangan.',
    'Mampu bekerja dalam tim, teliti saat mendata bantuan, dan mengikuti arahan koordinator lapangan.',
    'assets/images/volunteer_bantuan.jpg',
  ),
  _VolunteerLocalProgram(
    'Pemulihan Wilayah Terdampak Banjir',
    'Kabupaten Agam, Sumatera Barat',
    '5–6 Desember 2026',
    'Tim Relawan Banjir Sumbar',
    'Bersama relawan lainnya, membantu warga menata kembali lingkungan dan fasilitas setelah banjir.',
    'Membersihkan fasilitas bersama, membantu penataan perlengkapan, dan mendukung pemulihan area terdampak.',
    'Bersedia mengikuti arahan koordinator, mampu bekerja sama, dan menjaga keselamatan selama kegiatan.',
    'assets/images/volunteer_pemulihan_pascabanjir.jpg',
  ),
];

class _VolunteerLocalPhoto extends StatelessWidget {
  const _VolunteerLocalPhoto({required this.path, this.height = 210});
  final String path;
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    width: double.infinity,
    child: Image.asset(
      path,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => const ColoredBox(
        color: Color(0xFFE4EFF8),
        child: Center(
          child: Icon(
            Icons.volunteer_activism,
            color: Color(0xFF1675C5),
            size: 64,
          ),
        ),
      ),
    ),
  );
}

class _VolunteerLocalCard extends StatelessWidget {
  const _VolunteerLocalCard({required this.index});
  final int index;
  @override
  Widget build(BuildContext context) {
    final p = _volunteerPrograms[index];
    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 2,
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _VolunteerLocalPhoto(path: p.image, height: 185),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Chip(label: Text('Pendaftaran dibuka')),
                const SizedBox(height: 8),
                Text(
                  p.title,
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF20354C),
                  ),
                ),
                const SizedBox(height: 12),
                _ProgramLine(icon: Icons.place_outlined, label: p.location),
                _ProgramLine(icon: Icons.event_outlined, label: p.schedule),
                _ProgramLine(icon: Icons.groups_outlined, label: p.organizer),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => _VolunteerLocalDetail(index: index),
                      ),
                    ),
                    child: const Text('Lihat Detail'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VolunteerInfoCard extends StatelessWidget {
  const _VolunteerInfoCard({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title, description;
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFE3EAF1)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFFE9F4FF),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFF1675C5)),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF20354C),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.55,
                  color: Color(0xFF526476),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _VolunteerLocalDetail extends StatelessWidget {
  const _VolunteerLocalDetail({required this.index});
  final int index;
  @override
  Widget build(BuildContext context) {
    final p = _volunteerPrograms[index];
    return Scaffold(
      backgroundColor: const Color(0xFFF3F7FB),
      appBar: AppBar(
        title: const Text('Detail Volunteer'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: const _DonationNavigationBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: _VolunteerLocalPhoto(path: p.image, height: 235),
              ),
              const SizedBox(height: 20),
              const Align(
                alignment: Alignment.centerLeft,
                child: Chip(label: Text('Pendaftaran dibuka')),
              ),
              const SizedBox(height: 10),
              Text(
                p.title,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                  color: Color(0xFF20354C),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                p.description,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.6,
                  color: Color(0xFF526476),
                ),
              ),
              const SizedBox(height: 20),
              _VolunteerInfoCard(
                icon: Icons.info_outline,
                title: 'Informasi Kegiatan',
                description: '${p.location}\n${p.schedule}\n${p.organizer}',
              ),
              _VolunteerInfoCard(
                icon: Icons.volunteer_activism_outlined,
                title: 'Tugas Relawan',
                description: p.tasks,
              ),
              _VolunteerInfoCard(
                icon: Icons.fact_check_outlined,
                title: 'Persyaratan Peserta',
                description: p.requirements,
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(54),
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _VolunteerLocalForm(index: index),
                  ),
                ),
                icon: const Icon(Icons.how_to_reg_outlined),
                label: const Text('Daftar Volunteer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VolunteerLocalForm extends StatefulWidget {
  const _VolunteerLocalForm({required this.index});
  final int index;
  @override
  State<_VolunteerLocalForm> createState() => _VolunteerLocalFormState();
}

class _VolunteerLocalFormState extends State<_VolunteerLocalForm> {
  final _key = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _domicile = TextEditingController();
  final _skills = TextEditingController();
  final _reason = TextEditingController();
  bool _consent = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _domicile, _skills, _reason]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool optional = false,
    int lines = 1,
    TextInputType? type,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validate,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      controller: controller,
      maxLines: lines,
      keyboardType: type,
      inputFormatters: formatters,
      style: const TextStyle(fontSize: 16),
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: lines > 1,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 17,
          vertical: 18,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD6E2ED)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFD6E2ED)),
        ),
      ),
      validator: (value) {
        if (!optional && (value?.trim().isEmpty ?? true)) {
          return '$label wajib diisi';
        }
        return validate?.call(value);
      },
    ),
  );

  void _continue() {
    if (!(_key.currentState?.validate() ?? false)) return;
    if (!_consent) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Centang persetujuan terlebih dahulu.')),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _VolunteerLocalSummary(
          index: widget.index,
          name: _name.text.trim(),
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          domicile: _domicile.text.trim(),
          skills: _skills.text.trim(),
          reason: _reason.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _volunteerPrograms[widget.index];
    return Scaffold(
      backgroundColor: const Color(0xFFF3F7FB),
      appBar: AppBar(
        title: const Text('Form Volunteer'),
        backgroundColor: AppTheme.primary,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: const _DonationNavigationBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Form(
            key: _key,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 20, 18, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Program yang dipilih',
                        style: TextStyle(color: Color(0xFF60768A)),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        p.title,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF20354C),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${p.location} • ${p.schedule}',
                        style: const TextStyle(color: Color(0xFF526476)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'Data Diri',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF20354C),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Lengkapi informasi berikut untuk mendaftar sebagai relawan.',
                  style: TextStyle(height: 1.5, color: Color(0xFF526476)),
                ),
                const SizedBox(height: 20),
                _field(
                  'Nama lengkap',
                  _name,
                  type: TextInputType.name,
                  formatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z\s]')),
                  ],
                  validate: (v) =>
                      RegExp(r'^[a-zA-Z]+(?:\s+[a-zA-Z]+)*$')
                          .hasMatch(v?.trim() ?? '')
                      ? null
                      : 'Nama hanya boleh berisi huruf',
                ),
                _field(
                  'Nomor WhatsApp',
                  _phone,
                  type: TextInputType.phone,
                  formatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(15),
                  ],
                  validate: (v) =>
                      (v?.length ?? 0) < 10 ? 'Nomor minimal 10 digit' : null,
                ),
                _field(
                  'Email',
                  _email,
                  type: TextInputType.emailAddress,
                  validate: (v) =>
                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                          .hasMatch(v?.trim() ?? '')
                      ? null
                      : 'Format email tidak valid',
                ),
                _field('Domisili', _domicile),
                const SizedBox(height: 10),
                const Text(
                  'Informasi Tambahan',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF20354C),
                  ),
                ),
                const SizedBox(height: 16),
                _field(
                  'Keahlian / pengalaman (opsional)',
                  _skills,
                  optional: true,
                  lines: 3,
                ),
                _field('Alasan bergabung', _reason, lines: 3),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                  title: const Text(
                    'Saya menyetujui penggunaan data untuk pendaftaran volunteer.',
                    style: TextStyle(fontSize: 14, height: 1.45),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const SizedBox(height: 14),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                  ),
                  onPressed: _continue,
                  child: const Text('Lanjut ke Ringkasan'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VolunteerLocalSummary extends StatefulWidget {
  const _VolunteerLocalSummary({
    required this.index,
    required this.name,
    required this.phone,
    required this.email,
    required this.domicile,
    required this.skills,
    required this.reason,
  });
  final int index;
  final String name, phone, email, domicile, skills, reason;
  @override
  State<_VolunteerLocalSummary> createState() => _VolunteerLocalSummaryState();
}

class _VolunteerLocalSummaryState extends State<_VolunteerLocalSummary> {
  bool _saving = false;
  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final prefix = 'banjir_volunteer_${widget.index}_';
      await prefs.setString('${prefix}name', widget.name);
      await prefs.setString('${prefix}phone', widget.phone);
      await prefs.setString('${prefix}email', widget.email);
      await prefs.setString('${prefix}domicile', widget.domicile);
      await prefs.setString('${prefix}skills', widget.skills);
      await prefs.setString('${prefix}reason', widget.reason);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pendaftaran berhasil disimpan.')),
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pendaftaran gagal disimpan. Silakan coba lagi.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF3F7FB),
    appBar: AppBar(
      title: const Text('Ringkasan Volunteer'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    bottomNavigationBar: const _DonationNavigationBar(),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Konfirmasi Pendaftaran',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Text(
              'Periksa kembali informasi sebelum menyimpan pendaftaran.',
            ),
            const SizedBox(height: 22),
            _SummaryLine(
              label: 'Program',
              value: _volunteerPrograms[widget.index].title,
            ),
            _SummaryLine(label: 'Nama lengkap', value: widget.name),
            _SummaryLine(label: 'WhatsApp', value: widget.phone),
            _SummaryLine(label: 'Email', value: widget.email),
            _SummaryLine(label: 'Domisili', value: widget.domicile),
            _SummaryLine(
              label: 'Keahlian / pengalaman',
              value: widget.skills.isEmpty ? '-' : widget.skills,
            ),
            _SummaryLine(label: 'Alasan bergabung', value: widget.reason),
            const SizedBox(height: 24),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Menyimpan...' : 'Simpan Pendaftaran'),
            ),
          ],
        ),
      ),
    ),
  );
}

class VolunteerDetailScreen extends StatefulWidget {
  const VolunteerDetailScreen({
    super.key,
    required this.apiClient,
    required this.programId,
  });
  final VolunteerApiClient apiClient;
  final String programId;
  @override
  State<VolunteerDetailScreen> createState() => _VolunteerDetailScreenState();
}

class _VolunteerDetailScreenState extends State<VolunteerDetailScreen> {
  VolunteerProgram? _program;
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
      final p = await widget.apiClient.fetchProgram(widget.programId);
      if (mounted) setState(() => _program = p);
    } on VolunteerApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Detail program gagal dimuat.');
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detail Volunteer'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
      leading: IconButton(
        key: const Key('volunteer-detail-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      actions: [
        IconButton(
          key: const Key('volunteer-detail-refresh'),
          tooltip: 'Muat ulang',
          onPressed: _loading ? null : _load,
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
                Text(_error!, textAlign: TextAlign.center),
                FilledButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            ),
          )
        : _program == null
        ? const SizedBox()
        : _buildProgram(_program!),
    bottomNavigationBar: _DonationNavigationBar(),
  );
  Widget _buildProgram(VolunteerProgram p) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: AspectRatio(
              aspectRatio: 1.9,
              child: _VolunteerPhoto(url: p.imageUrl, label: p.title),
            ),
          ),
          const SizedBox(height: 13),
          Text(
            p.title,
            key: const Key('volunteer-detail-title'),
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Text(p.description, style: const TextStyle(height: 1.5)),
          const SizedBox(height: 16),
          _ProgramLine(icon: Icons.location_on_outlined, label: p.location),
          _ProgramLine(icon: Icons.calendar_month_outlined, label: p.schedule),
          if (p.organizer.isNotEmpty)
            _ProgramLine(icon: Icons.groups_outlined, label: p.organizer),
          const SizedBox(height: 12),
          const Text(
            'Tugas relawan',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(p.tasks, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 14),
          const Text(
            'Persyaratan peserta',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 5),
          Text(p.requirements, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('volunteer-register'),
              onPressed: p.registrationOpen
                  ? () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => VolunteerRegistrationScreen(
                          program: p,
                          apiClient: widget.apiClient,
                        ),
                      ),
                    )
                  : null,
              child: Text(
                p.registrationOpen ? 'Daftar Volunteer' : 'Pendaftaran ditutup',
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class VolunteerRegistrationScreen extends StatefulWidget {
  const VolunteerRegistrationScreen({
    super.key,
    required this.program,
    required this.apiClient,
  });
  final VolunteerProgram program;
  final VolunteerApiClient apiClient;
  @override
  State<VolunteerRegistrationScreen> createState() =>
      _VolunteerRegistrationScreenState();
}

class _VolunteerRegistrationScreenState
    extends State<VolunteerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _formScrollController = ScrollController();
  final _serverErrorSummaryKey = GlobalKey();
  final Map<String, GlobalKey> _serverErrorTargets = {
    for (final field in const [
      'program_id',
      'full_name',
      'place_of_birth',
      'date_of_birth',
      'whatsapp',
      'email',
      'domicile',
      'social_media',
      'skills',
      'motivation',
      'consent',
      'doc_ktp',
      'doc_student_card',
      'doc_guardian_permission',
      'doc_health_certificate',
      'documents_total',
    ])
      field: GlobalKey(),
  };
  final _fullName = TextEditingController(),
      _placeOfBirth = TextEditingController(),
      _dateOfBirth = TextEditingController(),
      _whatsapp = TextEditingController(),
      _email = TextEditingController(),
      _domicile = TextEditingController(),
      _socialMedia = TextEditingController(),
      _skills = TextEditingController(),
      _motivation = TextEditingController();
  bool _saving = false, _consent = false, _submitted = false;
  String? _error;
  Map<String, String> _fieldErrors = {};
  Map<String, String> _unmappedServerErrors = {};
  final Map<
    String,
    ({String name, String? extension, int size, Uint8List bytes})
  >
  _documents = {};
  @override
  void dispose() {
    _fullName.dispose();
    _placeOfBirth.dispose();
    _dateOfBirth.dispose();
    _whatsapp.dispose();
    _email.dispose();
    _domicile.dispose();
    _socialMedia.dispose();
    _skills.dispose();
    _motivation.dispose();
    _formScrollController.dispose();
    super.dispose();
  }

  void _scrollToFirstServerError(Map<String, String> errors) {
    GlobalKey? target;
    for (final field in errors.keys) {
      final candidate = _serverErrorTargets[field];
      if (candidate?.currentContext != null) {
        target = candidate;
        break;
      }
    }
    final context =
        target?.currentContext ?? _serverErrorSummaryKey.currentContext;
    if (context != null) {
      Scrollable.ensureVisible(
        context,
        alignment: 0.16,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  String? _required(String? v, String label) {
    final s = v?.trim() ?? '';
    return s.isEmpty
        ? '$label wajib diisi.'
        : s.length > 240
        ? '$label terlalu panjang.'
        : null;
  }

  String? _phone(String? v) {
    final d = (v ?? '').replaceAll(RegExp(r'\D'), '');
    return d.length < 9 || d.length > 15
        ? 'Masukkan nomor WhatsApp yang valid.'
        : null;
  }

  String? _emailValid(String? v) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch((v ?? '').trim())
      ? null
      : 'Masukkan alamat email yang valid.';
  Future<void> _chooseDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDate: DateTime(now.year - 20, now.month, now.day),
    );
    if (picked != null) {
      _dateOfBirth.text =
          '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _chooseDocument(String field) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
    );
    if (file == null) return;
    final reportedSize = file.lengthSync() ?? await file.length();
    final bytes = await file.readAsBytes();
    final size = reportedSize ?? bytes.length;
    if (size > 5 * 1024 * 1024) {
      setState(() => _fieldErrors[field] = 'Ukuran maksimal 5 MiB.');
      return;
    }
    setState(() {
      _documents[field] = (
        name: file.name,
        extension: file.extension,
        size: bytes.length,
        bytes: bytes,
      );
      _fieldErrors.remove(field);
    });
  }

  Future<void> _submit() async {
    if (_saving || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = {};
      _unmappedServerErrors = {};
    });
    try {
      final receipt = await widget.apiClient.submitRegistration(
        programId: widget.program.id,
        fields: {
          'full_name': _fullName.text.trim(),
          'place_of_birth': _placeOfBirth.text.trim(),
          'date_of_birth': _dateOfBirth.text.trim(),
          'whatsapp': _whatsapp.text.trim(),
          'email': _email.text.trim(),
          'domicile': _domicile.text.trim(),
          'social_media': _socialMedia.text.trim(),
          'skills': _skills.text.trim(),
          'motivation': _motivation.text.trim(),
          'consent': 'true',
        },
        documents: {
          for (final entry in _documents.entries)
            entry.key: (
              name: entry.value.name,
              mimeType: switch (entry.value.extension?.toLowerCase()) {
                'pdf' => 'application/pdf',
                'jpg' || 'jpeg' => 'image/jpeg',
                'png' => 'image/png',
                _ => 'application/octet-stream',
              },
              bytes: entry.value.bytes,
            ),
        },
      );
      if (mounted && receipt.status == 'received') {
        setState(() => _submitted = true);
      }
    } on VolunteerApiException catch (e) {
      if (mounted) {
        final unmapped = <String, String>{
          for (final entry in e.fieldErrors.entries)
            if (!_serverErrorTargets.containsKey(entry.key))
              entry.key: entry.value,
        };
        setState(() {
          _error = e.fieldErrors.isEmpty ? e.message : null;
          _fieldErrors = e.fieldErrors;
          _unmappedServerErrors = unmapped;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToFirstServerError(e.fieldErrors);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Pendaftaran gagal dikirim. Isian tetap tersimpan; coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _input(
    TextEditingController c,
    String label,
    String key,
    String field, {
    String? Function(String?)? validator,
    int lines = 1,
    TextInputType? keyboard,
  }) => KeyedSubtree(
    key: _serverErrorTargets[field],
    child: TextFormField(
      key: Key(key),
      controller: c,
      maxLines: lines,
      keyboardType: keyboard,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        errorText: _fieldErrors[field],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('volunteer-form-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: const Text('Form Volunteer'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            key: const Key('volunteer-registration-form-scroll'),
            controller: _formScrollController,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null || _unmappedServerErrors.isNotEmpty)
                  KeyedSubtree(
                    key: _serverErrorSummaryKey,
                    child: Card(
                      color: Theme.of(context).colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_error != null)
                              Text(
                                _error!,
                                key: const Key('volunteer-submit-error'),
                              ),
                            for (final entry in _unmappedServerErrors.entries)
                              Text('${entry.key}: ${entry.value}'),
                          ],
                        ),
                      ),
                    ),
                  ),
                KeyedSubtree(
                  key: _serverErrorTargets['program_id'],
                  child: Card(
                    child: ListTile(
                      title: Text(
                        widget.program.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${widget.program.location} · ${widget.program.schedule}',
                      ),
                    ),
                  ),
                ),
                if (_fieldErrors['program_id'] != null)
                  Text(
                    _fieldErrors['program_id']!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                const SizedBox(height: 14),
                const Text(
                  'Data pendaftaran akan dikirim kepada pengelola program. Pendaftaran diterima untuk ditinjau dan bukan berarti otomatis diterima sebagai relawan.',
                  style: TextStyle(color: AppTheme.textSecondary, height: 1.45),
                ),
                const SizedBox(height: 16),
                _input(
                  _fullName,
                  'Nama lengkap',
                  'volunteer-name',
                  'full_name',
                  validator: (v) => _required(v, 'Nama lengkap'),
                ),
                const SizedBox(height: 12),
                _input(
                  _placeOfBirth,
                  'Tempat lahir',
                  'volunteer-place-of-birth',
                  'place_of_birth',
                  validator: (v) => _required(v, 'Tempat lahir'),
                ),
                const SizedBox(height: 12),
                KeyedSubtree(
                  key: _serverErrorTargets['date_of_birth'],
                  child: TextFormField(
                    key: const Key('volunteer-date-of-birth'),
                    controller: _dateOfBirth,
                    readOnly: true,
                    onTap: _saving ? null : _chooseDob,
                    validator: (v) => _required(v, 'Tanggal lahir'),
                    decoration: InputDecoration(
                      labelText: 'Tanggal lahir',
                      hintText: 'YYYY-MM-DD',
                      border: const OutlineInputBorder(),
                      suffixIcon: const Icon(Icons.calendar_month),
                      errorText: _fieldErrors['date_of_birth'],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _input(
                  _whatsapp,
                  'Nomor WhatsApp',
                  'volunteer-whatsapp',
                  'whatsapp',
                  keyboard: TextInputType.phone,
                  validator: _phone,
                ),
                const SizedBox(height: 12),
                _input(
                  _email,
                  'Email',
                  'volunteer-email',
                  'email',
                  keyboard: TextInputType.emailAddress,
                  validator: _emailValid,
                ),
                const SizedBox(height: 12),
                _input(
                  _domicile,
                  'Domisili',
                  'volunteer-domicile',
                  'domicile',
                  validator: (v) => _required(v, 'Domisili'),
                ),
                const SizedBox(height: 12),
                _input(
                  _socialMedia,
                  'Media sosial aktif (mis. URL profil)',
                  'volunteer-social-media',
                  'social_media',
                  keyboard: TextInputType.url,
                  validator: (v) => _required(v, 'Media sosial'),
                ),
                const SizedBox(height: 12),
                KeyedSubtree(
                  key: _serverErrorTargets['documents_total'],
                  child: const Text(
                    'Dokumen pendukung (opsional sementara). BRD menyebut KTP/kartu pelajar atau mahasiswa, izin orang tua/wali, dan surat keterangan sehat; kewajiban tiap dokumen, batas usia, serta kondisi izin wali belum ditetapkan. Format PDF/JPEG/PNG, maksimal 5 MiB per dokumen dan 20 MiB total.',
                  ),
                ),
                if (_fieldErrors['documents_total'] != null)
                  Text(
                    _fieldErrors['documents_total']!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                for (final entry in const <String, String>{
                  'doc_ktp': 'KTP',
                  'doc_student_card': 'Kartu mahasiswa/pelajar',
                  'doc_guardian_permission': 'Izin orang tua/wali',
                  'doc_health_certificate': 'Surat keterangan sehat',
                }.entries) ...[
                  const SizedBox(height: 8),
                  KeyedSubtree(
                    key: _serverErrorTargets[entry.key],
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _documents[entry.key]?.name ??
                                '${entry.value} — belum dipilih (opsional)',
                          ),
                        ),
                        TextButton(
                          onPressed: _saving
                              ? null
                              : () => _chooseDocument(entry.key),
                          child: const Text('Pilih berkas'),
                        ),
                        if (_documents.containsKey(entry.key))
                          IconButton(
                            onPressed: _saving
                                ? null
                                : () => setState(
                                    () => _documents.remove(entry.key),
                                  ),
                            icon: const Icon(Icons.close),
                            tooltip: 'Hapus pilihan',
                          ),
                      ],
                    ),
                  ),
                  if (_fieldErrors[entry.key] != null)
                    Text(
                      _fieldErrors[entry.key]!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
                _input(
                  _skills,
                  'Keahlian/pengalaman (opsional)',
                  'volunteer-skills',
                  'skills',
                  lines: 3,
                ),
                const SizedBox(height: 12),
                _input(
                  _motivation,
                  'Alasan bergabung',
                  'volunteer-motivation',
                  'motivation',
                  lines: 4,
                  validator: (v) => (v?.trim().length ?? 0) < 10
                      ? 'Jelaskan alasan bergabung (minimal 10 karakter).'
                      : null,
                ),
                KeyedSubtree(
                  key: _serverErrorTargets['consent'],
                  child: FormField<bool>(
                    validator: (v) => v == true
                        ? null
                        : 'Persetujuan penggunaan data wajib dicentang.',
                    builder: (f) => Column(
                      children: [
                        CheckboxListTile(
                          key: const Key('volunteer-consent'),
                          contentPadding: EdgeInsets.zero,
                          value: _consent,
                          onChanged: (v) {
                            setState(() => _consent = v ?? false);
                            f.didChange(_consent);
                          },
                          title: const Text(
                            'Saya setuju data ini digunakan untuk memproses pendaftaran volunteer.',
                          ),
                          controlAffinity: ListTileControlAffinity.leading,
                        ),
                        if (_fieldErrors['consent'] != null ||
                            f.errorText != null)
                          Text(
                            _fieldErrors['consent'] ?? f.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_submitted)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Text(
                      'Pendaftaran diterima untuk ditinjau. Ini bukan konfirmasi diterima sebagai relawan.',
                      key: Key('volunteer-submitted'),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    key: const Key('volunteer-submit'),
                    onPressed: _saving || _submitted ? null : _submit,
                    child: _saving
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Kirim Pendaftaran'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: _DonationNavigationBar(),
  );
}

class _VolunteerPhoto extends StatelessWidget {
  const _VolunteerPhoto({required this.url, required this.label});
  final Uri? url;
  final String label;
  @override
  Widget build(BuildContext context) => url == null
      ? const ColoredBox(
          color: Color(0xFFE7EFF7),
          child: Center(
            child: Icon(
              Icons.volunteer_activism_outlined,
              size: 38,
              color: AppTheme.primary,
            ),
          ),
        )
      : Image.network(
          url.toString(),
          fit: BoxFit.cover,
          semanticLabel: label,
          loadingBuilder: (_, child, p) => p == null
              ? child
              : const ColoredBox(
                  color: Color(0xFFE7EFF7),
                  child: Center(child: CircularProgressIndicator()),
                ),
          errorBuilder: (_, _, _) => const ColoredBox(
            color: Color(0xFFE7EFF7),
            child: Center(child: Text('Gambar belum tersedia')),
          ),
        );
}

class _ProgramLine extends StatelessWidget {
  const _ProgramLine({required this.icon, required this.label});
  final IconData icon;
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 19, color: AppTheme.primary),
        const SizedBox(width: 8),
        Expanded(child: Text(label, style: const TextStyle(height: 1.35))),
      ],
    ),
  );
}

// Kegiatan demonstrasi untuk tampilan Figma. Data dan tanggal bersifat contoh.
class _DemoActivity {
  const _DemoActivity(
    this.title,
    this.category,
    this.date,
    this.location,
    this.imagePath,
    this.description,
    this.objectives,
    this.activities,
  );
  final String title, category, date, location, imagePath, description;
  final List<String> objectives, activities;
}

const _demoActivities = <_DemoActivity>[
  _DemoActivity(
    'Perawatan & Pemeriksaan Peralatan',
    'Pemeliharaan Alat',
    '24 Oktober 2026, 09:00 WIB',
    'Posko Padang',
    'assets/images/kegiatan_perawatan_alat.jpg',
    'Pemeriksaan rutin peralatan pendukung penanganan banjir untuk memastikan kesiapan operasional saat dibutuhkan.',
    [
      'Menjaga kesiapan peralatan penanganan banjir',
      'Mengidentifikasi kebutuhan perawatan sebelum penggunaan',
    ],
    [
      'Memeriksa kondisi fisik dan fungsi peralatan',
      'Mencatat hasil pemeriksaan',
      'Melakukan perawatan ringan sesuai kebutuhan',
    ],
  ),
  _DemoActivity(
    'Operasional dan Koordinasi di Posko',
    'Operasional Posko',
    '25 Oktober 2026, 08:00 WIB',
    'Posko Utama Padang',
    'assets/images/kegiatan_operasional_posko.jpg',
    'Koordinasi petugas dan relawan di posko untuk mendukung kelancaran penyampaian informasi serta pembagian tugas penanganan banjir.',
    [
      'Mendukung koordinasi antarpetugas dan relawan',
      'Mempermudah pencatatan kebutuhan serta informasi lapangan',
    ],
    [
      'Melakukan pengarahan dan pembagian tugas',
      'Merekap laporan dan kebutuhan lapangan',
      'Menyusun tindak lanjut operasional posko',
    ],
  ),
];

class _ActivitiesHome extends StatelessWidget {
  const _ActivitiesHome({required this.apiClient, required this.onSelect});
  // Dipertahankan untuk kompatibilitas dengan pemanggil dan API lama.
  final ActivityApiClient apiClient;
  final ValueChanged<ActivityDocument> onSelect;

  @override
  Widget build(BuildContext context) => ListView(
    key: const Key('donation-activities-list'),
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Text(
          'Dokumentasi kegiatan penanganan banjir di Sumatera Barat.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      ),
      for (final activity in _demoActivities)
        Card(
          margin: const EdgeInsets.only(bottom: 14),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _DemoActivityDetailScreen(activity: activity),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 540;
                  final photo = ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: SizedBox(
                      width: wide ? 210 : double.infinity,
                      height: wide ? 155 : 180,
                      child: _DemoActivityPhoto(activity: activity),
                    ),
                  );
                  final info = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activity.category,
                        style: const TextStyle(
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        activity.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ActivityInfoLine(
                        Icons.calendar_today_outlined,
                        activity.date,
                      ),
                      const SizedBox(height: 7),
                      _ActivityInfoLine(
                        Icons.location_on_outlined,
                        activity.location,
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  _DemoActivityDetailScreen(activity: activity),
                            ),
                          ),
                          label: const Text('Lihat Detail'),
                          icon: const Icon(Icons.chevron_right),
                          iconAlignment: IconAlignment.end,
                        ),
                      ),
                    ],
                  );
                  return wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            photo,
                            const SizedBox(width: 16),
                            Expanded(child: info),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [photo, const SizedBox(height: 12), info],
                        );
                },
              ),
            ),
          ),
        ),
      const Text(
        'Data kegiatan di atas merupakan simulasi untuk kebutuhan demonstrasi aplikasi.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
      ),
    ],
  );
}

class _DemoActivityPhoto extends StatelessWidget {
  const _DemoActivityPhoto({required this.activity});
  final _DemoActivity activity;
  @override
  Widget build(BuildContext context) => Image.asset(
    activity.imagePath,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => const ColoredBox(
      color: Color(0xFFE7EFF7),
      child: Center(
        child: Icon(Icons.image_outlined, color: AppTheme.primary, size: 42),
      ),
    ),
  );
}

class _ActivityInfoLine extends StatelessWidget {
  const _ActivityInfoLine(this.icon, this.value);
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppTheme.primary, size: 18),
      const SizedBox(width: 8),
      Expanded(child: Text(value)),
    ],
  );
}

class _DemoActivityDetailScreen extends StatelessWidget {
  const _DemoActivityDetailScreen({required this.activity});
  final _DemoActivity activity;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Detail Kegiatan'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 240,
                child: _DemoActivityPhoto(activity: activity),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              activity.category,
              style: const TextStyle(
                color: AppTheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              activity.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _ActivityInfoLine(Icons.calendar_today_outlined, activity.date),
            const SizedBox(height: 9),
            _ActivityInfoLine(Icons.location_on_outlined, activity.location),
            const SizedBox(height: 22),
            const Text(
              'Tentang Kegiatan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(activity.description, style: const TextStyle(height: 1.5)),
            const SizedBox(height: 20),
            const Text(
              'Tujuan Kegiatan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (final item in activity.objectives)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('• $item'),
              ),
            const SizedBox(height: 12),
            const Text(
              'Aktivitas yang Dilakukan',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            for (final item in activity.activities)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('• $item'),
              ),
            const SizedBox(height: 18),
            const Text(
              'Catatan: Informasi kegiatan ini adalah data simulasi, bukan laporan kejadian nyata.',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DonationNavigationBar extends StatelessWidget {
  const _DonationNavigationBar();

  @override
  Widget build(BuildContext context) => BottomNavigationBar(
    key: const Key('donation-navigation'),
    currentIndex: 2,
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
      if (index == 3) Navigator.of(context).pushNamed('/reports');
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
        activeIcon: Icon(Icons.volunteer_activism),
        label: 'Donasi',
      ),
      BottomNavigationBarItem(
        icon: Icon(Icons.assignment_outlined),
        label: 'Laporan',
      ),
    ],
  );
}
