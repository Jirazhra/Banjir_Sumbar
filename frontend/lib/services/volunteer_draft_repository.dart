import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class VolunteerDraftRepository {
  VolunteerDraftRepository({Future<SharedPreferences> Function()? preferencesProvider})
      : _preferencesProvider = preferencesProvider ?? SharedPreferences.getInstance;

  static const _storageKey = 'banjir_sumbar.volunteer_drafts.v1';
  final Future<SharedPreferences> Function() _preferencesProvider;

  Future<void> save({
    required String programId,
    required String fullName,
    required String whatsapp,
    required String email,
    required String domicile,
    required String skills,
    required String motivation,
  }) async {
    final preferences = await _preferencesProvider();
    final previous = preferences.getString(_storageKey);
    final drafts = <Object?>[];
    if (previous != null) {
      try {
        final decoded = jsonDecode(previous);
        if (decoded is List) drafts.addAll(decoded);
      } catch (_) {
        // Replace malformed local draft data with a clean list.
      }
    }
    drafts.add({
      'programId': programId,
      'fullName': fullName.trim(),
      'whatsapp': whatsapp.trim(),
      'email': email.trim(),
      'domicile': domicile.trim(),
      'skills': skills.trim(),
      'motivation': motivation.trim(),
      'createdAt': DateTime.now().toIso8601String(),
    });
    final saved = await preferences.setString(_storageKey, jsonEncode(drafts));
    if (!saved) throw StateError('Draft volunteer tidak tersimpan di perangkat.');
  }
}
