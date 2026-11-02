import 'package:flutter/material.dart';

import '../models/sitaba_station.dart';

String sitabaDisplayName(String sourceName) {
  final cleaned = sourceName
      .replaceAll(RegExp(r'\bDUGA\b', caseSensitive: false), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const acronyms = {'awlr', 'arr', 'cctv', 'bws', 'pda'};
  return cleaned
      .split(' ')
      .map((word) {
        final lower = word.toLowerCase();
        if (acronyms.contains(lower)) return lower.toUpperCase();
        final opening = word.startsWith('(') ? '(' : '';
        final closing = word.endsWith(')') ? ')' : '';
        final core = word.replaceAll(RegExp(r'^[()]|[()]$'), '').toLowerCase();
        if (core.isEmpty) return word;
        return '$opening${core[0].toUpperCase()}${core.substring(1)}$closing';
      })
      .join(' ');
}

bool sitabaNameMatches(SitabaStation station, String query) {
  final normalizedQuery = query.trim().toLowerCase();
  if (normalizedQuery.isEmpty) return true;
  final display = sitabaDisplayName(station.name).toLowerCase();
  final source = station.name.toLowerCase();
  return '$display $source'.contains(normalizedQuery);
}

Color sitabaStatusColor(String? status) {
  final match = status == null
      ? null
      : RegExp(
          r'^\s*siaga\s*([1-4])\s*$',
          caseSensitive: false,
        ).firstMatch(status);
  return switch (match?.group(1)) {
    '1' => const Color(0xFF219653),
    '2' || '3' => const Color(0xFFF2C94C),
    '4' => const Color(0xFFEB5757),
    _ => const Color(0xFF687780),
  };
}

Color sitabaStatusTextColor(String? status) {
  final match = status == null
      ? null
      : RegExp(
          r'^\s*siaga\s*([1-4])\s*$',
          caseSensitive: false,
        ).firstMatch(status);
  return match?.group(1) == '2' || match?.group(1) == '3'
      ? Colors.black
      : Colors.white;
}

/// Returns a district/city only when it is supplied by verified station
/// metadata. The current SITABA API response has coordinates but no
/// administrative-area metadata, so stations safely fall back to unknown.
String? sitabaAdministrativeArea(SitabaStation station) => null;
