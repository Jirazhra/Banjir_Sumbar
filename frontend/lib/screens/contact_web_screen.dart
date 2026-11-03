part of 'home_web_screen.dart';

/// Web presentation of the contacts in [ImportantContactDirectory].
class ContactWebScreen extends StatefulWidget {
  const ContactWebScreen({super.key, this.onNavigate});

  final ValueChanged<String>? onNavigate;

  @override
  State<ContactWebScreen> createState() => _ContactWebScreenState();
}

class _ContactWebScreenState extends State<ContactWebScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _search(String query) {
    final value = query.trim().toLowerCase();
    if (value.isEmpty) return;
    final destination = switch (true) {
      _ when value.contains('kontak') || value.contains('telepon') =>
        'Kontak Penting',
      _ when value.contains('hujan') || value.contains('curah') =>
        'Curah Hujan',
      _ when value.contains('siaga') || value.contains('peringatan') =>
        'Status Siaga',
      _ when value.contains('stasiun') || value.contains('peta') =>
        'Peta Stasiun',
      _ when value.contains('evakuasi') || value.contains('posko') =>
        'Titik Evakuasi',
      _ when value.contains('donasi') ||
            value.contains('relawan') ||
            value.contains('volunteer') =>
        'Donasi dan Volunteer',
      _ when value.contains('lapor') => 'Laporan',
      _ when value.contains('pengaturan') || value.contains('setelan') =>
        'Pengaturan',
      _ when value.contains('cuaca') || value.contains('prakiraan') =>
        'Prakiraan Cuaca',
      _ when value.contains('berita') || value.contains('kabar') => 'Berita',
      _ => null,
    };
    _searchController.clear();
    if (destination != null) {
      widget.onNavigate?.call(destination);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Menu atau informasi tidak ditemukan.')),
      );
    }
  }

  void _showNavigation(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final item in _HomeWebScreenState._navigation)
              ListTile(
                leading: Icon(item.icon),
                title: Text(item.title),
                selected: false,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  widget.onNavigate?.call(item.title);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: const Key('contact-web-screen'),
    backgroundColor: Colors.white,
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 980;
        final sidebarWidth = (constraints.maxWidth * .2).clamp(230.0, 315.0);
        final footer = _WebFooter(
          keyPrefix: 'contact-web',
          onOpenContacts: () {},
        );
        return Column(
          children: [
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (wide)
                    SizedBox(
                      width: sidebarWidth,
                      child: _WebSidebar(
                        destinations: _HomeWebScreenState._navigation,
                        selectedTitle: '',
                        keyPrefix: 'contact-web',
                        onSelect: (title) => widget.onNavigate?.call(title),
                      ),
                    ),
                  Expanded(
                    child: Column(
                      children: [
                        _WebSearchHeader(
                          controller: _searchController,
                          compact: !wide,
                          keyPrefix: 'contact-web',
                          onSearch: _search,
                          onMenu: () => _showNavigation(context),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            key: const Key('contact-web-scroll'),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 32 : 16,
                              12,
                              wide ? 32 : 16,
                              24,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 18),
                                  child: Text(
                                    'Kontak Penting',
                                    key: const Key('contact-web-page-title'),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontSize: wide ? 36 : 30,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                ),
                                for (final group in const [
                                  (title: 'Darurat', value: ImportantContactGroup.emergency),
                                  (title: 'Email', value: ImportantContactGroup.email),
                                  (title: 'Media Sosial', value: ImportantContactGroup.social),
                                ]) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      left: 4,
                                      bottom: 8,
                                    ),
                                    child: Text(
                                      group.title,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Card(
                                    color: const Color(0xFFE5F1F6),
                                    clipBehavior: Clip.antiAlias,
                                    margin: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(22),
                                    ),
                                    child: Column(
                                      children: [
                                        for (final contact
                                            in ImportantContactDirectory
                                                .inGroup(group.value))
                                          ImportantContactTile(
                                            contact: contact,
                                            keyPrefix: 'contact-web',
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 22),
                                ],
                                Text(
                                  ImportantContactDirectory.sourceNote,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTheme.textSecondary,
                                  ),
                                ),
                                if (!wide) ...[
                                  const SizedBox(height: 24),
                                  footer,
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (wide) footer,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );
}
