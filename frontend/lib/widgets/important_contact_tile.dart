import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/important_contact.dart';
import '../theme/app_theme.dart';

class ImportantContactTile extends StatelessWidget {
  const ImportantContactTile({
    super.key,
    required this.contact,
    this.compact = false,
    this.keyPrefix = 'important-contact',
  });

  final ImportantContact contact;
  final bool compact;
  final String keyPrefix;

  IconData get _icon => switch (contact.kind) {
    ImportantContactKind.phone => Icons.call_outlined,
    ImportantContactKind.email => Icons.email_outlined,
    ImportantContactKind.social => Icons.camera_alt_outlined,
  };

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: contact.value));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('${contact.value} disalin.')));
  }

  Future<void> _open(BuildContext context) async {
    final uri = contact.uri;
    if (uri == null) return;
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Offer copying if there is no compatible dialer, mail app, or browser.
    }
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: const Text(
          'Aplikasi untuk membuka kontak ini tidak tersedia.',
        ),
        action: SnackBarAction(label: 'Salin', onPressed: () => _copy(context)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListTile(
    key: Key('$keyPrefix-${contact.id}'),
    contentPadding: EdgeInsets.symmetric(
      horizontal: compact ? 8 : 14,
      vertical: compact ? 0 : 2,
    ),
    leading: CircleAvatar(
      backgroundColor: Colors.white,
      child: Icon(_icon, color: AppTheme.primary),
    ),
    title: Text(
      contact.name,
      style: const TextStyle(fontWeight: FontWeight.w700),
    ),
    subtitle: Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            contact.organization,
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
          const SizedBox(height: 2),
          Text(
            contact.value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              contact.description,
              style: TextStyle(
                fontSize: compact ? 11 : 12,
                color: AppTheme.textSecondary,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    ),
    trailing: IconButton(
      key: Key('copy-contact-${contact.id}'),
      tooltip: 'Salin ${contact.value}',
      icon: const Icon(Icons.copy_outlined, color: AppTheme.primary, size: 20),
      onPressed: () => _copy(context),
    ),
    onTap: () => _open(context),
  );
}
