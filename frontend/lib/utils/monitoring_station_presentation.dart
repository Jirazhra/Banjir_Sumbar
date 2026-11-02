import '../models/admin_monitoring_station.dart';

const _westSumatraAdministrativeRegions = <String>{
  'Kabupaten Agam',
  'Kabupaten Dharmasraya',
  'Kabupaten Kepulauan Mentawai',
  'Kabupaten Lima Puluh Kota',
  'Kabupaten Padang Pariaman',
  'Kabupaten Pasaman',
  'Kabupaten Pasaman Barat',
  'Kabupaten Pesisir Selatan',
  'Kabupaten Sijunjung',
  'Kabupaten Solok',
  'Kabupaten Solok Selatan',
  'Kabupaten Tanah Datar',
  'Kota Bukittinggi',
  'Kota Padang',
  'Kota Padang Panjang',
  'Kota Pariaman',
  'Kota Payakumbuh',
  'Kota Sawahlunto',
  'Kota Solok',
};

/// Accept only stations whose stored area names a West Sumatra regency/city
/// and whose stored point falls inside a broad provincial sanity envelope.
/// This does not alter or infer coordinates; it only keeps inconsistent rows
/// out of the public status list.
bool hasVerifiedWestSumatraLocation(AdminMonitoringStation station) {
  if (station.latitude < -4 || station.latitude > 2) return false;
  if (station.longitude < 98 || station.longitude > 103) return false;
  final area = station.area.trim().replaceAll(RegExp(r'\s+'), ' ');
  return _westSumatraAdministrativeRegions.any((region) {
    final pattern = RegExp(
      '(^|[,;])\\s*${RegExp.escape(region)}\\s*(,|;|\$)',
      caseSensitive: false,
    );
    return pattern.hasMatch(area);
  });
}

String monitoringLocationLabel(AdminMonitoringStation station) {
  final area = station.area.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (area.toLowerCase() == 'kelurahan kuranji, kota padang') {
    // Kota Padang's official administrative listing places Kelurahan Kuranji
    // under Kecamatan Kuranji: https://lomba.dlh.padang.go.id/index.php/Statistik/getKecamatan/137109/Kuranji
    return 'Kelurahan Kuranji, Kecamatan Kuranji, Kota Padang';
  }
  return area;
}

String monitoringLocationTitle(AdminMonitoringStation station) {
  final firstArea = monitoringLocationLabel(station).split(',').first.trim();
  final locality = firstArea.replaceFirst(
    RegExp(r'^(Kelurahan|Kecamatan|Nagari)\s+', caseSensitive: false),
    '',
  );
  return 'Wilayah pemantauan $locality';
}

StationMeasurement? operationalWaterLevel(AdminMonitoringStation station) {
  final measurement = station.waterLevel;
  if (measurement == null || measurement.dataClassification != 'operational') {
    return null;
  }
  if (measurement.sourceName == null ||
      measurement.sourceName!.trim().isEmpty) {
    return null;
  }
  return measurement;
}
