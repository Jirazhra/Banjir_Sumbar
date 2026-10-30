import 'package:banjir_sumbar/models/flood_report.dart';
import 'package:banjir_sumbar/screens/admin_reports_screen.dart';
import 'package:banjir_sumbar/screens/report_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

FloodReport _report(FloodReportStatus status) => FloodReport(
  id: 'report-map-test',
  location: 'DATA UJI, Kota Padang',
  description: 'DATA UJI titik lokasi yang ditandai pelapor.',
  reportedAt: DateTime(2026, 10, 26, 10),
  occurredAt: DateTime(2026, 10, 26, 9),
  status: status,
  isSimulation: false,
  latitude: -0.9471,
  longitude: 100.3543,
);

void main() {
  testWidgets(
    'detail publik hanya menampilkan peta untuk laporan terverifikasi',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: ReportDetailScreen(report: _report(FloodReportStatus.pending)),
        ),
      );
      expect(find.byKey(const Key('report-location-detail-map')), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          home: ReportDetailScreen(report: _report(FloodReportStatus.verified)),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('report-location-detail-map')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Titik yang ditandai pelapor; lokasi ini bukan verifikasi kejadian.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'detail admin menampilkan titik pelapor beserta label non-verifikasi',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: AdminReportDetailScreen(
            client: AdminAuthClient(baseUrl: 'http://127.0.0.1:8000'),
            report: _report(FloodReportStatus.pending),
            onReportChanged: () async {},
            onSessionExpired: () {},
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const Key('report-location-detail-map')),
        findsOneWidget,
      );
      expect(
        find.text('Titik yang ditandai pelapor; bukan verifikasi kejadian.'),
        findsOneWidget,
      );
    },
  );
}
