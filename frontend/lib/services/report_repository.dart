import 'package:flutter/foundation.dart';

import '../models/flood_report.dart';

class ReportRepository extends ChangeNotifier {
  ReportRepository._();

  static final ReportRepository instance = ReportRepository._();

  final List<FloodReport> _reports = List.of(_sampleReports);

  List<FloodReport> get reports => List.unmodifiable(_reports);

  FloodReport? findById(String id) {
    for (final report in _reports) {
      if (report.id == id) return report;
    }
    return null;
  }

  FloodReport addPending({
    required String location,
    required String description,
    required DateTime reportedAt,
    required DateTime occurredAt,
    required Uint8List photoBytes,
    required String photoName,
    double? floodDepthCm,
  }) {
    final report = FloodReport(
      id: 'report-local-${DateTime.now().microsecondsSinceEpoch}',
      location: location.trim(), description: description.trim(), reportedAt: reportedAt, occurredAt: occurredAt,
      floodDepthCm: floodDepthCm, status: FloodReportStatus.pending,
      isSimulation: false, photoBytes: photoBytes, photoName: photoName,
    );
    _reports.add(report);
    _reports.sort((a, b) => b.reportedAt.compareTo(a.reportedAt));
    notifyListeners();
    return report;
  }

  /// Resets in-memory demo entries for repeatable widget tests.
  void resetToSamples() {
    _reports
      ..clear()
      ..addAll(_sampleReports);
    notifyListeners();
  }

  static final _simulationAnchor = DateTime.now();

  static final _sampleReports = <FloodReport>[
    FloodReport(
      id: 'report-simulation-001', location: 'Jalan Khatib Sulaiman, Kota Padang',
      description: 'Contoh laporan genangan setelah hujan, foto kejadian tidak tersedia.',
      reportedAt: _simulationAnchor.subtract(const Duration(minutes: 15)), occurredAt: _simulationAnchor.subtract(const Duration(minutes: 30)), floodDepthCm: 20,
      status: FloodReportStatus.verified, isSimulation: true,
      photoUrl: _exampleFloodPhotoUrl,
      photoCredit: _exampleFloodPhotoCredit,
      photoSourceUrl: _exampleFloodPhotoSourceUrl,
    ),
    FloodReport(
      id: 'report-simulation-002', location: 'Jalan Sudirman, Kota Bukittinggi',
      description: 'Contoh laporan genangan ringan di sekitar badan jalan.',
      reportedAt: _simulationAnchor.subtract(const Duration(minutes: 50)), occurredAt: _simulationAnchor.subtract(const Duration(hours: 1, minutes: 10)), floodDepthCm: 8,
      status: FloodReportStatus.pending, isSimulation: true,
      photoUrl: _exampleFloodPhotoUrl,
      photoCredit: _exampleFloodPhotoCredit,
      photoSourceUrl: _exampleFloodPhotoSourceUrl,
    ),
    FloodReport(
      id: 'report-simulation-003', location: 'Jalan Diponegoro, Kota Pariaman',
      description: 'Contoh laporan kondisi jalan tergenang, bukan laporan kejadian nyata.',
      reportedAt: _simulationAnchor.subtract(const Duration(hours: 12)), occurredAt: _simulationAnchor.subtract(const Duration(hours: 13)),
      status: FloodReportStatus.pending, isSimulation: true,
      photoUrl: _exampleFloodPhotoUrl,
      photoCredit: _exampleFloodPhotoCredit,
      photoSourceUrl: _exampleFloodPhotoSourceUrl,
    ),
  ];

  static const _exampleFloodPhotoUrl = 'https://upload.wikimedia.org/wikipedia/commons/b/bd/Akses_jalan_terputus_di_jalan_Sicincin-Malalak-Balingka_akibat_terjangan_banjir_bandang_yang_terjadi_di_Kecamatan_Malalak%2C_Kabupaten_Agam%2C_Sumatera_Barat%2C_30_11_2025.webp';
  static const _exampleFloodPhotoCredit = 'Foto BNPB, akses jalan Sicincin–Malalak–Balingka terdampak banjir bandang, 30 November 2025. Domain publik Indonesia. Foto ilustrasi; bukan bukti untuk laporan ini.';
  static const _exampleFloodPhotoSourceUrl = 'https://commons.wikimedia.org/wiki/File:Akses_jalan_terputus_di_jalan_Sicincin-Malalak-Balingka_akibat_terjangan_banjir_bandang_yang_terjadi_di_Kecamatan_Malalak,_Kabupaten_Agam,_Sumatera_Barat,_30_11_2025.webp';
}
