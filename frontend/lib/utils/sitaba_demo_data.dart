import 'package:flutter/material.dart';

import '../models/sitaba_station.dart';

/// Data ilustratif akademik. Nama, ID dan koordinat tetap dari SITABA.
class SitabaDemoData {
  const SitabaDemoData(this.area, this.cm, this.previousCm, this.thresholds);
  final String area;
  final int cm;
  final int previousCm;

  /// Batas awal Waspada, Siaga, Bahaya (cm); hanya untuk simulasi.
  final List<int> thresholds;
  String get trend => cm > previousCm
      ? 'Naik'
      : cm < previousCm
      ? 'Turun'
      : 'Stabil';
  IconData get trendIcon => cm > previousCm
      ? Icons.trending_up
      : cm < previousCm
      ? Icons.trending_down
      : Icons.trending_flat;
  Color get trendColor => cm > previousCm
      ? const Color(0xFFEB5757)
      : cm < previousCm
      ? const Color(0xFF1976D2)
      : const Color(0xFF526478);
  List<int> get history => [
    previousCm - 8,
    previousCm - 5,
    previousCm - 3,
    previousCm - 1,
    previousCm,
    cm,
  ];
}

SitabaDemoData? sitabaDemoFor(SitabaStation station) {
  final name = station.name.toUpperCase();
  if (name.contains('ANTOKAN')) {
    return const SitabaDemoData('Kabupaten Agam', 136, 142, [120, 170, 230]);
  }
  if (name.contains('BANGKO')) {
    return const SitabaDemoData('Kabupaten Solok Selatan', 154, 148, [
      130,
      190,
      250,
    ]);
  }
  if (name.contains('MANGOR')) {
    return const SitabaDemoData('Kabupaten Padang Pariaman', 140, 140, [
      130,
      190,
      250,
    ]);
  }
  if (name.contains('ANAI')) {
    return const SitabaDemoData('Kabupaten Padang Pariaman', 161, 158, [
      140,
      200,
      260,
    ]);
  }
  if (name.contains('KURANJI')) {
    return const SitabaDemoData('Kota Padang', 214, 209, [150, 220, 300]);
  }
  if (name.contains('BUNGUS')) {
    return const SitabaDemoData('Kota Padang', 122, 125, [120, 180, 240]);
  }
  return null;
}
