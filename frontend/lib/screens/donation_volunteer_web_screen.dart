part of 'home_web_screen.dart';

enum _CommunityTab { donation, volunteer, activities }

Widget _communityFormShell(BuildContext context, String title, Widget content,
    TextEditingController search, ValueChanged<String>? onNavigate) => LayoutBuilder(builder: (context, size) {
  final compact = size.maxWidth < 900;
  final destinations = _HomeWebScreenState._navigation;
  Widget footer() => _WebFooter(keyPrefix: 'donation-web', onOpenContacts: () => onNavigate?.call('Kontak Penting'));
  final page = Column(children: [
    _WebSearchHeader(controller: search, compact: compact, keyPrefix: 'donation-web', onSearch: (_) {}, onMenu: () => showModalBottomSheet<void>(context: context, builder: (ctx) => _WebSidebar(destinations: destinations, selectedTitle: 'Donasi dan Volunteer', keyPrefix: 'donation-web', onSelect: (s) { Navigator.pop(ctx); onNavigate?.call(s); }))),
    Padding(padding: const EdgeInsets.fromLTRB(16, 4, 24, 8), child: Row(children: [IconButton(tooltip: 'Kembali', onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back)), Expanded(child: Text(title, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)))])),
    Expanded(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [content, if (compact) ...[const SizedBox(height: 20), footer()]]))),
    if (!compact) footer(),
  ]);
  return Scaffold(body: Row(children: [if (!compact) SizedBox(width: (size.maxWidth * .22).clamp(240, 300), child: _WebSidebar(destinations: destinations, selectedTitle: 'Donasi dan Volunteer', keyPrefix: 'donation-web', onSelect: (s) => onNavigate?.call(s))), Expanded(child: page)]));
});

/// Web-only public pages for campaigns, volunteer programs, and activities.
class DonationVolunteerWebScreen extends StatefulWidget {
  const DonationVolunteerWebScreen({
    super.key,
    this.donationApiClient,
    this.volunteerApiClient,
    this.activityApiClient,
    this.onNavigate,
  });

  final DonationApiClient? donationApiClient;
  final VolunteerApiClient? volunteerApiClient;
  final ActivityApiClient? activityApiClient;
  final ValueChanged<String>? onNavigate;

  @override
  State<DonationVolunteerWebScreen> createState() =>
      _DonationVolunteerWebScreenState();
}

class _DonationVolunteerWebScreenState
    extends State<DonationVolunteerWebScreen> {
  late final DonationApiClient _donations =
      widget.donationApiClient ?? DonationApiClient();
  late final VolunteerApiClient _volunteers =
      widget.volunteerApiClient ?? VolunteerApiClient();
  late final ActivityApiClient _activities =
      widget.activityApiClient ?? ActivityApiClient();
  final _search = TextEditingController();
  _CommunityTab _tab = _CommunityTab.donation;
  String _query = '';
  List<DonationCampaign>? _campaigns;
  List<VolunteerProgram>? _programs;
  List<ActivityDocument>? _activityList;
  String? _donationError, _volunteerError, _activityError;
  bool _donationLoading = false, _volunteerLoading = false,
      _activityLoading = false;
  bool _detailLoading = false;
  DonationCampaign? _selectedCampaign;
  VolunteerProgram? _selectedProgram;
  ActivityDocument? _selectedActivity;
  DonationCampaignDetail? _campaignDetail;

  @override
  void initState() {
    super.initState();
    _loadDonations();
    _loadVolunteers();
    _loadActivities();
  }

  @override
  void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _loadDonations() async {
    if (_donationLoading) return;
    setState(() { _donationLoading = true; _donationError = null; });
    try { final rows = await _donations.fetchPublished(); if (mounted) setState(() { _campaigns = rows.where((row) => row.status == 'published').toList(); _donationLoading = false; }); }
    on DonationApiException catch (error) { if (mounted) setState(() { _donationError = error.message; _donationLoading = false; }); }
    on Object { if (mounted) setState(() { _donationError = 'Kampanye donasi belum berhasil dimuat.'; _donationLoading = false; }); }
  }
  Future<void> _loadVolunteers() async {
    if (_volunteerLoading) return;
    setState(() { _volunteerLoading = true; _volunteerError = null; });
    try { final rows = await _volunteers.fetchPrograms(); if (mounted) setState(() { _programs = rows.where((row) => row.status == 'published').toList(); _volunteerLoading = false; }); }
    on VolunteerApiException catch (error) { if (mounted) setState(() { _volunteerError = error.message; _volunteerLoading = false; }); }
    on Object { if (mounted) setState(() { _volunteerError = 'Program volunteer belum berhasil dimuat.'; _volunteerLoading = false; }); }
  }
  Future<void> _loadActivities() async {
    if (_activityLoading) return;
    setState(() { _activityLoading = true; _activityError = null; });
    try { final rows = await _activities.fetchPublished(); if (mounted) setState(() { _activityList = rows.where((row) => row.status == 'published').toList(); _activityLoading = false; }); }
    on ActivityApiException catch (error) { if (mounted) setState(() { _activityError = error.message; _activityLoading = false; }); }
    on Object { if (mounted) setState(() { _activityError = 'Kegiatan belum berhasil dimuat.'; _activityLoading = false; }); }
  }

  Future<void> _openCampaign(DonationCampaign campaign) async {
    if (_detailLoading) return;
    setState(() { _detailLoading = true; _selectedCampaign = campaign; _selectedProgram = null; _selectedActivity = null; _campaignDetail = null; });
    try {
      final detail = await _donations.fetchDetail(campaign.id);
      if (detail.campaign.id != campaign.id) {
        throw const DonationApiException('ID kampanye pada detail server tidak sesuai.');
      }
      if (mounted && _selectedCampaign?.id == campaign.id) {
        setState(() { _campaignDetail = detail; _detailLoading = false; });
      }
    }
    on DonationApiException catch (error) {
      if (mounted && _selectedCampaign?.id == campaign.id) {
        setState(() { _selectedCampaign = null; _campaignDetail = null; _detailLoading = false; });
        _message(error.message);
      }
    }
    on Object {
      if (mounted && _selectedCampaign?.id == campaign.id) {
        setState(() { _selectedCampaign = null; _campaignDetail = null; _detailLoading = false; });
        _message('Detail kampanye belum berhasil dimuat.');
      }
    }
  }
  Future<void> _openProgram(VolunteerProgram item) async {
    if (_detailLoading) return;
    setState(() { _detailLoading = true; _selectedProgram = item; _selectedCampaign = null; _selectedActivity = null; _campaignDetail = null; });
    try {
      final full = await _volunteers.fetchProgram(item.id);
      if (full.id != item.id) throw const VolunteerApiException('ID program pada detail server tidak sesuai.');
      if (mounted && _selectedProgram?.id == item.id) setState(() { _selectedProgram = full; _detailLoading = false; });
    }
    on VolunteerApiException catch (error) { if (mounted && _selectedProgram?.id == item.id) { setState(() { _selectedProgram = null; _detailLoading = false; }); _message(error.message); } }
    on Object { if (mounted && _selectedProgram?.id == item.id) { setState(() { _selectedProgram = null; _detailLoading = false; }); _message('Detail program belum berhasil dimuat.'); } }
  }
  Future<void> _openActivity(ActivityDocument item) async {
    if (_detailLoading) return;
    setState(() { _detailLoading = true; _selectedActivity = item; _selectedCampaign = null; _selectedProgram = null; _campaignDetail = null; });
    try {
      final full = await _activities.fetchDetail(item.id);
      if (full.id != item.id) throw const ActivityApiException('ID kegiatan pada detail server tidak sesuai.');
      if (mounted && _selectedActivity?.id == item.id) setState(() { _selectedActivity = full; _detailLoading = false; });
    }
    on ActivityApiException catch (error) { if (mounted && _selectedActivity?.id == item.id) { setState(() { _selectedActivity = null; _detailLoading = false; }); _message(error.message); } }
    on Object { if (mounted && _selectedActivity?.id == item.id) { setState(() { _selectedActivity = null; _detailLoading = false; }); _message('Detail kegiatan belum berhasil dimuat.'); } }
  }
  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  void _back() => setState(() { _detailLoading = false; _selectedCampaign = null; _campaignDetail = null; _selectedProgram = null; _selectedActivity = null; });

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    final compact = constraints.maxWidth < 900;
    final destinations = _HomeWebScreenState._navigation;
    Widget footer() => _WebFooter(keyPrefix: 'donation-web', onOpenContacts: () => widget.onNavigate?.call('Kontak Penting'));
    final body = Column(children: [
      _WebSearchHeader(controller: _search, compact: compact, keyPrefix: 'donation-web', hintText: 'Cari kampanye, program, atau kegiatan', onSearch: (v) => setState(() => _query = v.trim().toLowerCase()), onMenu: () => showModalBottomSheet<void>(context: context, builder: (ctx) => _WebSidebar(destinations: destinations, selectedTitle: 'Donasi dan Volunteer', keyPrefix: 'donation-web', onSelect: (s) { Navigator.pop(ctx); widget.onNavigate?.call(s); }))),
      Expanded(child: ListView(padding: EdgeInsets.fromLTRB(compact ? 16 : 36, 18, compact ? 16 : 36, 20), children: [
        Row(children: [if (_selectedCampaign != null || _selectedProgram != null || _selectedActivity != null) IconButton(onPressed: _back, icon: const Icon(Icons.arrow_back)), Expanded(child: Text(_detailTitle, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800))) ]),
        if (_selectedCampaign != null) _campaignDetail == null ? const LinearProgressIndicator() : _campaignDetailView(_campaignDetail!),
        if (_selectedProgram != null) _detailLoading ? const LinearProgressIndicator() : _programDetailView(_selectedProgram!),
        if (_selectedActivity != null) _detailLoading ? const LinearProgressIndicator() : _activityDetailView(_selectedActivity!),
        if (_selectedCampaign == null && _selectedProgram == null && _selectedActivity == null) ...[
          const Text('Informasi dan kesempatan untuk ikut membantu masyarakat Sumatera Barat.', style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 20), _tabs(), const SizedBox(height: 20),
          if (_tab == _CommunityTab.donation) _donationContent(compact),
          if (_tab == _CommunityTab.volunteer) _volunteerContent(compact),
          if (_tab == _CommunityTab.activities) _activityContent(compact),
        ],
        if (compact) ...[const SizedBox(height: 20), footer()],
      ])),
      if (!compact) footer(),
    ]);
    return Scaffold(key: const Key('donation-volunteer-web-screen'), body: Row(children: [if (!compact) SizedBox(width: (constraints.maxWidth * .22).clamp(240, 300), child: _WebSidebar(destinations: destinations, selectedTitle: 'Donasi dan Volunteer', keyPrefix: 'donation-web', onSelect: (s) => widget.onNavigate?.call(s))), Expanded(child: body)]));
  });

  String get _detailTitle => _selectedCampaign != null ? (_campaignDetail?.campaign.title ?? 'Kampanye donasi') : _selectedProgram?.title ?? _selectedActivity?.title ?? 'Donasi & volunteer';
  Widget _tabs() => Row(
    key: const Key('donation-web-tabs'),
    children: [
      _tabButton('DONASI', _CommunityTab.donation),
      _tabButton('VOLUNTEER', _CommunityTab.volunteer),
      _tabButton('KEGIATAN', _CommunityTab.activities),
    ],
  );

  Widget _tabButton(String text, _CommunityTab tab) => Expanded(
    child: Material(
      color: _tab == tab ? AppTheme.primary : const Color(0xFFBCD7F2),
      child: InkWell(
        key: Key('donation-web-tab-${tab.name}'),
        onTap: () => setState(() { _tab = tab; _query = ''; _search.clear(); }),
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border.all(color: const Color(0xFF91AFCB))),
          child: Text(
            text,
            style: TextStyle(
              color: _tab == tab ? Colors.white : Colors.black87,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    ),
  );
  List<T> _filtered<T>(List<T> rows, String Function(T) text) => rows.where((r) => text(r).toLowerCase().contains(_query)).toList();
  Widget _donationContent(bool compact) {
    if (_donationLoading) {
      return _communityStatePanel(
        key: const Key('donation-web-loading'),
        icon: Icons.hourglass_top,
        title: 'Memuat kampanye donasi',
        message: 'Mengambil kampanye yang tersedia dari server.',
        action: const CircularProgressIndicator(),
      );
    }
    if (_donationError != null) {
      return _communityStatePanel(
        key: const Key('donation-web-error'),
        icon: Icons.cloud_off_outlined,
        title: 'Kampanye belum dapat dimuat',
        message: _donationError!,
        action: OutlinedButton.icon(
          key: const Key('donation-web-retry'),
          onPressed: _loadDonations,
          icon: const Icon(Icons.refresh),
          label: const Text('Coba lagi'),
        ),
      );
    }
    final rows = _filtered(_campaigns ?? const <DonationCampaign>[], (c) => '${c.title} ${c.description} ${c.location}');
    if (rows.isEmpty) {
      final searching = _query.isNotEmpty;
      return _communityStatePanel(
        key: const Key('donation-web-empty'),
        icon: Icons.volunteer_activism_outlined,
        title: searching
            ? 'Tidak ada kampanye yang cocok'
            : 'Belum ada kampanye donasi aktif',
        message: searching
            ? 'Hapus pencarian untuk melihat kembali kampanye yang tersedia.'
            : 'Kampanye akan tampil di sini setelah tersedia dan memenuhi masa publikasinya.',
        action: searching
            ? OutlinedButton.icon(
                onPressed: () => setState(() { _query = ''; _search.clear(); }),
                icon: const Icon(Icons.clear),
                label: const Text('Hapus pencarian'),
              )
            : OutlinedButton.icon(
                key: const Key('donation-web-empty-retry'),
                onPressed: _loadDonations,
                icon: const Icon(Icons.refresh),
                label: const Text('Muat ulang'),
              ),
      );
    }
    final featured = _query.isEmpty;
    final otherCampaigns = rows.skip(featured ? 1 : 0).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (featured) ...[
        const Text('Kampanye donasi', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        _featuredCampaign(rows.first, compact),
      ],
      if (otherCampaigns.isNotEmpty || !featured) ...[
        const SizedBox(height: 24),
        Text(featured ? 'Donasi dan kegiatan lainnya' : 'Hasil pencarian', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        _cardGrid<DonationCampaign>(otherCampaigns, compact, (campaign) => _campaignCard(campaign)),
      ],
    ]);
  }

  Widget _communityStatePanel({
    required Key key,
    required IconData icon,
    required String title,
    required String message,
    required Widget action,
  }) => Container(
    key: key,
    width: double.infinity,
    padding: const EdgeInsets.all(28),
    decoration: BoxDecoration(
      color: const Color(0xFFBCD7F2),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFF91AFCB)),
      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 5, offset: Offset(0, 3))],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 46, color: AppTheme.primary),
        const SizedBox(height: 12),
        Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.textSecondary)),
        const SizedBox(height: 16),
        action,
      ],
    ),
  );

  Widget _apiEmptyNotice({required Key key, required String message, required VoidCallback onRetry}) => Container(
    key: key,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: const Color(0xFFEAF3FB), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFBCD7F2))),
    child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [const Icon(Icons.info_outline, color: AppTheme.primary), const SizedBox(width: 10), Expanded(child: Text(message)), TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Muat ulang'))]),
  );

  Widget _featuredCampaign(DonationCampaign campaign, bool compact) {
    final details = Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(campaign.title, style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(campaign.description, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 12),
          if (campaign.location.isNotEmpty) _detailLine('Lokasi', campaign.location),
          _detailLine('Pengelola', campaign.organizer),
          if (campaign.startsAt != null || campaign.endsAt != null)
            _detailLine('Periode', '${formatDonationDate(campaign.startsAt)} – ${formatDonationDate(campaign.endsAt)}'),
          const SizedBox(height: 10),
          Text('${formatRupiah(campaign.totalCollectedRupiah)} terkumpul', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          if (campaign.targetRupiah != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(value: campaign.progress),
            const SizedBox(height: 5),
            Text('Target ${formatRupiah(campaign.targetRupiah!)}'),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('donation-web-featured-donate'),
              onPressed: () => _openCampaign(campaign),
              child: const Text('Donasi sekarang'),
            ),
          ),
        ],
      ),
    );
    return Card(
      key: Key('donation-web-featured-${campaign.id}'),
      color: const Color(0xFFBCD7F2),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Color(0xFF91AFCB)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final horizontal = !compact && constraints.maxWidth >= 760;
          final image = ClipRRect(
            borderRadius: BorderRadius.circular(horizontal ? 14 : 0),
            child: _communityImage(campaign.imageUrl, horizontal ? 330 : 220),
          );
          return horizontal
              ? Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 4, child: image),
                      Expanded(flex: 6, child: details),
                    ],
                  ),
                )
              : Column(children: [image, details]);
        },
      ),
    );
  }
  Widget _volunteerContent(bool compact) {
    if (_volunteerLoading) return const Center(child: Padding(padding: EdgeInsets.all(36), child: CircularProgressIndicator()));
    if (_volunteerError != null) return _retry(_volunteerError!, _loadVolunteers);
    final rows = _filtered((_programs ?? const []).where((p) => p.status == 'published').toList(), (p) => '${p.title} ${p.description} ${p.location} ${p.schedule}');
    if (rows.isEmpty) {
      return _apiEmptyNotice(
        key: const Key('volunteer-web-empty'),
        message: _query.isEmpty
            ? 'Belum ada program volunteer yang tersedia.'
            : 'Tidak ada program volunteer yang cocok dengan pencarian.',
        onRetry: _loadVolunteers,
      );
    }
    return _cardGrid<VolunteerProgram>(rows, compact, (p) => _programCard(p));
  }
  Widget _activityContent(bool compact) {
    if (_activityLoading) return const Center(child: Padding(padding: EdgeInsets.all(36), child: CircularProgressIndicator()));
    if (_activityError != null) return _retry(_activityError!, _loadActivities);
    final rows = _filtered((_activityList ?? const []).where((a) => a.status == 'published').toList(), (a) => '${a.title} ${a.summary} ${a.location}');
    if (rows.isEmpty) return _apiEmptyNotice(key: const Key('activity-web-empty'), message: 'Belum ada kegiatan publik yang tersedia dari API.', onRetry: _loadActivities);
    return _cardGrid<ActivityDocument>(rows, compact, (a) => _activityCard(a));
  }
  Widget _cardGrid<T>(List<T> rows, bool compact, Widget Function(T) card) => LayoutBuilder(builder: (context, box) { final count = box.maxWidth >= 1050 ? 3 : box.maxWidth >= 650 ? 2 : 1; return Wrap(spacing: 16, runSpacing: 16, children: rows.map((r) => SizedBox(width: (box.maxWidth - (count - 1) * 16) / count, child: card(r))).toList()); });
  Widget _campaignCard(DonationCampaign c, {bool featured = false}) => _baseCard(image: c.imageUrl, title: c.title, subtitle: c.location.isEmpty ? c.organizer : c.location, description: c.description, action: 'Lihat detail', onTap: () => _openCampaign(c), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${formatRupiah(c.totalCollectedRupiah)} terkumpul', style: const TextStyle(fontWeight: FontWeight.w700)), if (c.targetRupiah != null) ...[const SizedBox(height: 8), LinearProgressIndicator(value: c.progress), const SizedBox(height: 4), Text('Target ${formatRupiah(c.targetRupiah!)}')]]), featured: featured);
  Widget _programCard(VolunteerProgram p) => _baseCard(image: p.imageUrl?.toString(), title: p.title, subtitle: p.location, description: p.description, action: 'Lihat detail', onTap: () => _openProgram(p), child: Text(p.registrationOpen ? 'Pendaftaran dibuka' : 'Pendaftaran ditutup', style: TextStyle(color: p.registrationOpen ? Colors.green.shade800 : AppTheme.textSecondary, fontWeight: FontWeight.w700)));
  Widget _activityCard(ActivityDocument a) => _baseCard(image: a.imageUrl, title: a.title, subtitle: '${a.location} · ${formatActivityDate(a.eventDate)}', description: a.summary, action: 'Lihat kegiatan', onTap: () => _openActivity(a));
  Widget _imagePlaceholder(double height, String message) => Container(
    height: height,
    width: double.infinity,
    color: const Color(0xFFE4EFF8),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.image_not_supported_outlined, size: 34, color: AppTheme.textSecondary),
      const SizedBox(height: 6),
      Text(message, style: const TextStyle(color: AppTheme.textSecondary)),
    ]),
  );

  Widget _communityImage(String? url, double height) => url == null || url.isEmpty
      ? _imagePlaceholder(height, 'Gambar belum tersedia')
      : Image.network(url, height: height, width: double.infinity, fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _imagePlaceholder(height, 'Gambar tidak dapat dimuat'));

  Widget _baseCard({String? image, required String title, required String subtitle, required String description, required String action, required VoidCallback onTap, Widget? child, bool featured = false}) => Card(clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_communityImage(image, featured ? 210 : 150), Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(fontSize: featured ? 23 : 18, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Text(subtitle, style: const TextStyle(color: AppTheme.textSecondary)), const SizedBox(height: 10), Text(description, maxLines: featured ? 4 : 3, overflow: TextOverflow.ellipsis), if (child != null) Padding(padding: const EdgeInsets.only(top: 12), child: child), Align(alignment: Alignment.centerRight, child: TextButton.icon(onPressed: onTap, icon: const Icon(Icons.arrow_forward), label: Text(action)))]))])));
  Widget _retry(String error, VoidCallback retry) => Center(child: Column(children: [Text(error), const SizedBox(height: 8), OutlinedButton.icon(onPressed: retry, icon: const Icon(Icons.refresh), label: const Text('Coba lagi'))]));
  Widget _empty(String message) => Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(message, textAlign: TextAlign.center)));

  Widget _campaignDetailView(DonationCampaignDetail d) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const SizedBox(height: 16), ClipRRect(borderRadius: BorderRadius.circular(14), child: _communityImage(d.campaign.imageUrl, 260)), const SizedBox(height: 16), Text(d.campaign.description, style: const TextStyle(height: 1.6)), const SizedBox(height: 10), Text('Pengelola: ${d.campaign.organizer}'), if (d.campaign.location.isNotEmpty) Text('Lokasi: ${d.campaign.location}'), if (d.campaign.startsAt != null || d.campaign.endsAt != null) Text('Periode: ${formatDonationDate(d.campaign.startsAt)} – ${formatDonationDate(d.campaign.endsAt)}'), const SizedBox(height: 14), Text('${formatRupiah(d.campaign.totalCollectedRupiah)} terkumpul${d.campaign.targetRupiah == null ? '' : ' dari ${formatRupiah(d.campaign.targetRupiah!)}'}'), const SizedBox(height: 18), if (d.paymentAccount == null) const Text('Informasi rekening belum tersedia.'), if (d.paymentAccount case final account?) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(account.bankName, style: const TextStyle(fontWeight: FontWeight.bold)), SelectableText(account.accountNumber), Text('a.n. ${account.accountName}'), if (account.instructions.isNotEmpty) Text(account.instructions)]))), const SizedBox(height: 16), FilledButton.icon(key: const Key('donation-web-confirm-transfer'), onPressed: d.paymentAccount == null || d.campaign.status != 'published' ? null : () async { final result = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _DonationWebForm(campaign: d.campaign, api: _donations, onNavigate: widget.onNavigate))); if (result == true && mounted) _back(); }, icon: const Icon(Icons.upload_file), label: const Text('Konfirmasi transfer'))]);
  Widget _programDetailView(VolunteerProgram p) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const SizedBox(height: 18), ClipRRect(borderRadius: BorderRadius.circular(14), child: _communityImage(p.imageUrl?.toString(), 240)), Text(p.description, style: const TextStyle(height: 1.6)), const SizedBox(height: 12), _detailLine('Lokasi', p.location), _detailLine('Jadwal', p.schedule), _detailLine('Tugas', p.tasks), _detailLine('Persyaratan', p.requirements), if (p.organizer.isNotEmpty) _detailLine('Penyelenggara', p.organizer), const SizedBox(height: 16), FilledButton(onPressed: p.registrationOpen ? () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _VolunteerWebForm(program: p, api: _volunteers, onNavigate: widget.onNavigate))) : null, child: Text(p.registrationOpen ? 'Daftar volunteer' : 'Pendaftaran ditutup'))]);
  Widget _activityDetailView(ActivityDocument a) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const SizedBox(height: 18), ClipRRect(borderRadius: BorderRadius.circular(14), child: _communityImage(a.imageUrl, 240)), Text('${a.location} · ${formatActivityDate(a.eventDate)}'), const SizedBox(height: 14), Text(a.content, style: const TextStyle(height: 1.6)), if (a.organizer.isNotEmpty) _detailLine('Penyelenggara', a.organizer), if (a.volunteerProgramId != null) TextButton(onPressed: () async { final p = VolunteerProgram(id: a.volunteerProgramId!, title: '', description: '', location: '', schedule: '', tasks: '', requirements: '', registrationStatus: 'closed', status: 'published'); await _openProgram(p); }, child: const Text('Lihat program volunteer terkait'))]);
  Widget _detailLine(String label, String value) => Padding(padding: const EdgeInsets.only(top: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(label, style: const TextStyle(fontWeight: FontWeight.bold)), Text(value, style: const TextStyle(height: 1.5))]));
}

class _DonationWebForm extends StatefulWidget {
  const _DonationWebForm({required this.campaign, required this.api, this.onNavigate});
  final DonationCampaign campaign; final DonationApiClient api; final ValueChanged<String>? onNavigate;
  @override State<_DonationWebForm> createState() => _DonationWebFormState();
}
class _DonationWebFormState extends State<_DonationWebForm> {
  final _amount = TextEditingController(), _name = TextEditingController(), _contact = TextEditingController();
  final _shellSearch = TextEditingController();
  final _photoPicker = DeviceReportPhotoPicker(); ReportPhotoSelection? _proof; bool _anonymous = false, _sending = false, _pickingProof = false; String? _error;
  @override void dispose() { _amount.dispose(); _name.dispose(); _contact.dispose(); _shellSearch.dispose(); super.dispose(); }
  Future<void> _pick() async {
    if (_pickingProof || _sending) return;
    setState(() => _pickingProof = true);
    try {
      final proof = await _photoPicker.pickImage();
      if (proof != null && mounted) setState(() { _proof = proof; _error = null; });
    } on Object {
      if (mounted) setState(() => _error = 'Bukti transfer belum dapat dipilih.');
    } finally {
      if (mounted) setState(() => _pickingProof = false);
    }
  }
  Future<void> _submit() async {
    if (_sending || _pickingProof) return;
    final amount = DonationService.parsePositiveRupiah(_amount.text);
    final name = _name.text.trim();
    final contact = _contact.text.trim();
    final proof = _proof;
    if (amount == null ||
        proof == null ||
        (!_anonymous && (name.isEmpty || name.runes.length > 180)) ||
        contact.runes.length > 254 ||
        (contact.isNotEmpty && contact.length < 5) ||
        proof.bytes.length > 5 * 1024 * 1024) {
      setState(() => _error = 'Periksa nominal, nama, dan bukti transfer.'); return;
    }
    setState(() { _sending = true; _error = null; });
    try {
      final id = await widget.api.submit(campaignId: widget.campaign.id, amountRupiah: amount, donorName: _anonymous ? '' : name, donorContact: contact, anonymous: _anonymous, proof: proof);
      if (!mounted) return;
      await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
        title: const Text('Konfirmasi terkirim'),
        content: Text('ID: $id\nStatus: Menunggu verifikasi. Pengiriman ini belum membuktikan pembayaran berhasil.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Selesai'))],
      ));
      if (mounted) Navigator.pop(context, true);
    } on DonationApiException catch (e) { if (mounted) setState(() => _error = e.message); }
    finally { if (mounted) setState(() => _sending = false); }
  }
  @override Widget build(BuildContext context) {
    final form = Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.campaign.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        TextField(key: const Key('donation-web-amount'), controller: _amount, keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], decoration: const InputDecoration(labelText: 'Nominal transfer (Rp)')),
        if (!_anonymous) TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nama')),
        TextField(controller: _contact, decoration: const InputDecoration(labelText: 'Kontak (opsional)')),
        CheckboxListTile(value: _anonymous, onChanged: (v) => setState(() => _anonymous = v ?? false), title: const Text('Tampilkan sebagai anonim')),
        OutlinedButton.icon(onPressed: _pickingProof || _sending ? null : _pick, icon: const Icon(Icons.image), label: Text(_pickingProof ? 'Membuka pemilih berkas…' : _proof?.name ?? 'Unggah bukti transfer')),
        if (_proof != null) const Text('Bukti transfer: maksimal 5 MiB; JPEG, PNG, atau WebP.'),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
    FilledButton(onPressed: _sending || _pickingProof ? null : _submit, child: _sending ? const CircularProgressIndicator() : const Text('Kirim konfirmasi')),
      ])),
    ));
    return _communityFormShell(context, 'Konfirmasi transfer', form, _shellSearch, widget.onNavigate);
  }
}

class _VolunteerWebForm extends StatefulWidget {
  const _VolunteerWebForm({required this.program, required this.api, this.onNavigate});
  final VolunteerProgram program; final VolunteerApiClient api; final ValueChanged<String>? onNavigate;
  @override State<_VolunteerWebForm> createState() => _VolunteerWebFormState();
}
class _VolunteerWebFormState extends State<_VolunteerWebForm> {
  final _form = GlobalKey<FormState>(); final Map<String, TextEditingController> _fields = {for (final k in const ['full_name','place_of_birth','date_of_birth','whatsapp','email','domicile','social_media','skills','motivation']) k: TextEditingController()};
  final _shellSearch = TextEditingController();
  final Map<String, ({String name, String? extension, Uint8List bytes})> _docs = {}; bool _consent = false, _saving = false, _pickingDocument = false; String? _error; VolunteerRegistrationReceipt? _receipt;
  @override void dispose() { for (final c in _fields.values) { c.dispose(); } _shellSearch.dispose(); super.dispose(); }
  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = DateTime(now.year - 20, now.month, now.day);
    final picked = await showDatePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime(now.year, now.month, now.day), initialDate: initial);
    if (picked != null && mounted) _fields['date_of_birth']!.text = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
  }
  Future<void> _document(String field) async {
    if (_pickingDocument || _saving) return;
    setState(() { _pickingDocument = true; _error = null; });
    try {
      final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf','jpg','jpeg','png']);
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 5 * 1024 * 1024) { setState(() => _error = 'Ukuran maksimal tiap dokumen 5 MiB.'); return; }
      final total = _docs.entries.where((e) => e.key != field).fold<int>(bytes.length, (s,e) => s + e.value.bytes.length);
      if (total > 20 * 1024 * 1024) { setState(() => _error = 'Ukuran seluruh dokumen maksimal 20 MiB.'); return; }
      setState(() { _docs[field] = (name: file.name, extension: file.extension, bytes: bytes); _error = null; });
    } on Object {
      if (mounted) setState(() => _error = 'Dokumen belum dapat dipilih. Isian dan berkas sebelumnya tetap tersedia.');
    } finally {
      if (mounted) setState(() => _pickingDocument = false);
    }
  }
  Future<void> _submit() async { if (_saving || _pickingDocument || !_form.currentState!.validate()) return; if (!_consent) { setState(() => _error = 'Persetujuan wajib diberikan.'); return; } setState(() { _saving = true; _error = null; }); try { final receipt = await widget.api.submitRegistration(programId: widget.program.id, fields: {for (final e in _fields.entries) e.key: e.value.text.trim(), 'consent':'true'}, documents: {for (final e in _docs.entries) e.key: (name:e.value.name, mimeType:switch(e.value.extension?.toLowerCase()) {'pdf'=>'application/pdf','jpg'||'jpeg'=>'image/jpeg','png'=>'image/png',_=>'application/octet-stream'}, bytes:e.value.bytes)}); if (mounted) setState(() => _receipt = receipt); } on VolunteerApiException catch (e) { if (mounted) setState(() => _error = e.message); } finally { if (mounted) setState(() => _saving = false); } }
  @override Widget build(BuildContext context) {
    if (_receipt != null) {
      final confirmation = Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle, size: 56, color: Colors.green),
        const Text('Pendaftaran diterima server', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        SelectableText('ID: ${_receipt!.id}'), Text('Status: ${_receipt!.status}'),
        const Text('Data dan dokumen pendaftar tidak ditampilkan pada halaman publik.'),
        FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Selesai')),
      ])));
      return _communityFormShell(context, 'Pendaftaran volunteer', confirmation, _shellSearch, widget.onNavigate);
    }
    final form = Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: Form(
      key: _form,
      child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(widget.program.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        for (final e in _fields.entries) _field(e.key, e.value),
        for (final e in const {'doc_ktp':'KTP','doc_student_card':'Kartu pelajar/mahasiswa','doc_guardian_permission':'Izin orang tua/wali','doc_health_certificate':'Surat keterangan sehat'}.entries)
          OutlinedButton(onPressed: _saving || _pickingDocument ? null : () => _document(e.key), child: Text(_pickingDocument ? 'Membuka pemilih berkas…' : _docs[e.key]?.name ?? 'Pilih ${e.value} (opsional)')),
        const Text('PDF/JPEG/PNG; maksimal 5 MiB per dokumen dan 20 MiB total.'),
        CheckboxListTile(value: _consent, onChanged: (v) => setState(() => _consent = v ?? false), title: const Text('Saya menyetujui pemrosesan data untuk pendaftaran program ini.')),
        if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
        FilledButton(onPressed: _saving || _pickingDocument ? null : _submit, child: _saving ? const CircularProgressIndicator() : const Text('Kirim pendaftaran')),
      ])),
    )));
    return _communityFormShell(context, 'Formulir volunteer', form, _shellSearch, widget.onNavigate);
  }
  Widget _field(String key, TextEditingController controller) {
    const labels = {
      'full_name': 'Nama lengkap',
      'place_of_birth': 'Tempat lahir',
      'date_of_birth': 'Tanggal lahir (YYYY-MM-DD)',
      'whatsapp': 'WhatsApp',
      'email': 'Email',
      'domicile': 'Domisili',
      'social_media': 'Media sosial',
      'skills': 'Keahlian (opsional)',
      'motivation': 'Motivasi',
    };
    const maxLengths = {
      'full_name': 180,
      'place_of_birth': 120,
      'date_of_birth': 10,
      'whatsapp': 32,
      'email': 254,
      'domicile': 240,
      'social_media': 500,
      'skills': 1000,
      'motivation': 2000,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextFormField(
        controller: controller,
        readOnly: key == 'date_of_birth',
        onTap: key == 'date_of_birth' ? _pickBirthDate : null,
        maxLines: key == 'motivation' ? 4 : 1,
        keyboardType: key == 'email'
            ? TextInputType.emailAddress
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: labels[key],
          suffixIcon: key == 'date_of_birth'
              ? const Icon(Icons.calendar_month_outlined)
              : null,
        ),
        validator: (value) {
          final text = value?.trim() ?? '';
          if (key == 'skills' && text.isEmpty) return null;
          if (text.isEmpty) return 'Wajib diisi.';
          if (text.runes.length > maxLengths[key]!) {
            return 'Maksimal ${maxLengths[key]} karakter.';
          }
          if (key == 'email' &&
              !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text)) {
            return 'Email tidak valid.';
          }
          if (key == 'whatsapp') {
            final digits = text.replaceAll(RegExp(r'\D'), '').length;
            if (digits < 9 || digits > 15) {
              return 'Nomor WhatsApp tidak valid.';
            }
          }
          if (key == 'motivation' && text.runes.length < 10) {
            return 'Minimal 10 karakter.';
          }
          if (key == 'date_of_birth') {
            final date = DateTime.tryParse(text);
            final now = DateTime.now().toUtc().add(const Duration(hours: 7));
            final isFuture = date != null &&
                (date.year > now.year ||
                    date.year == now.year && date.month > now.month ||
                    date.year == now.year &&
                        date.month == now.month &&
                        date.day > now.day);
            if (date == null ||
                date.toIso8601String().substring(0, 10) != text ||
                isFuture) {
              return 'Gunakan tanggal valid sampai hari ini.';
            }
          }
          return null;
        },
      ),
    );
  }
}
