import 'package:flutter/material.dart';
import '../models/important_contact.dart';
import '../services/settings_navigation.dart';
import '../theme/app_theme.dart';
import '../widgets/app_bottom_navigation_bar.dart';
import '../widgets/important_contact_tile.dart';

class ContactScreen extends StatelessWidget {
  const ContactScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(key: const Key('contacts-back'), tooltip: 'Kembali ke Pengaturan', icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop()),
      title: const Text('Kontak Penting'), centerTitle: true,
      backgroundColor: AppTheme.primary, foregroundColor: Colors.white,
      actions: [IconButton(key: const Key('contacts-settings'), tooltip: 'Pengaturan', icon: const Icon(Icons.settings), onPressed: () => SettingsNavigation.open(context))],
    ),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
      children: [
        const _ContactGroup(title: 'Darurat', group: ImportantContactGroup.emergency, emptyIcon: Icons.call_outlined),
        const SizedBox(height: 22),
        const _ContactGroup(title: 'Email', group: ImportantContactGroup.email, emptyIcon: Icons.email_outlined),
        const SizedBox(height: 22),
        const _ContactGroup(title: 'Media Sosial', group: ImportantContactGroup.social, emptyIcon: Icons.public),
      ],
    ))),
    bottomNavigationBar: const AppBottomNavigationBar(),
  );
}

class _ContactGroup extends StatelessWidget {
  const _ContactGroup({required this.title, required this.group, required this.emptyIcon});
  final String title;
  final ImportantContactGroup group;
  final IconData emptyIcon;

  @override
  Widget build(BuildContext context) {
    final contacts = ImportantContactDirectory.inGroup(group);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.only(left: 4, bottom: 9), child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
      Card(color: const Color(0xFFDDEAF4), clipBehavior: Clip.antiAlias, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)), child: Column(children: [
        if (contacts.isEmpty)
          ListTile(
            key: Key('contact-unavailable-${group.name}'),
            leading: CircleAvatar(backgroundColor: Colors.white, child: Icon(emptyIcon, color: AppTheme.textSecondary)),
            title: const Text('Kontak belum tersedia', style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle: const Text('Belum ada kontak Sumatra Barat yang dapat diverifikasi.'),
            trailing: const Icon(Icons.chevron_right, color: Colors.black26),
            onTap: null,
          )
        else
          ...contacts.map((contact) => ImportantContactTile(contact: contact)),
      ])),
      Padding(padding: const EdgeInsets.fromLTRB(5, 7, 5, 0), child: Text(ImportantContactDirectory.sourceNote, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary, height: 1.35))),
    ]);
  }
}

