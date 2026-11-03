import 'dart:async';

import 'package:banjir_sumbar/models/flood_report.dart';
import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/services/admin_map_location_provider.dart';
import 'package:banjir_sumbar/services/report_api_client.dart';
import 'package:banjir_sumbar/services/report_photo_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final recent = DateTime(2026, 11, 2, 8);
  final pendingReport = FloodReport(
    id: 'report-existing-1',
    location: 'Jalan Batang Arau, Kota Padang',
    description: 'Genangan terlihat pada ruas jalan di sekitar lokasi.',
    occurredAt: recent.subtract(const Duration(minutes: 15)),
    reportedAt: recent,
    status: FloodReportStatus.pending,
    isSimulation: false,
    floodDepthCm: 24,
    latitude: -0.95,
    longitude: 100.36,
  );
  final verifiedReport = FloodReport(
    id: 'report-existing-2',
    location: 'Jalan Kuranji, Kota Padang',
    description: 'Air mulai surut dan kondisi sudah dipantau petugas.',
    occurredAt: recent.subtract(const Duration(hours: 1)),
    reportedAt: recent.subtract(const Duration(minutes: 30)),
    status: FloodReportStatus.verified,
    isSimulation: false,
    latitude: -0.91,
    longitude: 100.4,
  );

  Future<void> showPage(
    WidgetTester tester, {
    required Future<List<FloodReport>> Function() loader,
    Size size = const Size(1440, 1000),
  }) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: ReportWebScreen(reportLoader: loader)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('desktop memakai shell Web, API data, dan marker koordinat', (
    tester,
  ) async {
    await showPage(tester, loader: () async => [pendingReport, verifiedReport]);

    expect(find.byKey(const Key('report-web-screen')), findsOneWidget);
    expect(find.byKey(const Key('report-web-nav-Laporan')), findsOneWidget);
    expect(find.byKey(const Key('report-web-sidebar-header')), findsOneWidget);
    expect(find.byKey(const Key('report-web-footer')), findsOneWidget);
    expect(find.text('Urutan: Laporan Terbaru'), findsOneWidget);
    expect(
      find.byKey(const Key('report-web-marker-report-existing-1')),
      findsOneWidget,
    );
    expect(find.text('Tinggi genangan 24 cm'), findsOneWidget);
    final logo = tester.widget<Image>(find.byKey(const Key('report-web-logo')));
    expect(
      (logo.image as AssetImage).assetName,
      'assets/images/logo-transparant.png',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('daftar menunjukkan loading sampai sumber selesai', (
    tester,
  ) async {
    final pending = Completer<List<FloodReport>>();
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(home: ReportWebScreen(reportLoader: () => pending.future)),
    );
    await tester.pump();
    expect(find.byKey(const Key('report-web-loading')), findsOneWidget);
    pending.complete(const []);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report-web-empty')), findsOneWidget);
  });

  testWidgets('filter pencarian dan detail mempertahankan ID laporan', (
    tester,
  ) async {
    await showPage(tester, loader: () async => [pendingReport, verifiedReport]);

    await tester.tap(find.byKey(const Key('report-web-filter-verified')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('report-web-card-report-existing-2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('report-web-card-report-existing-1')),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const Key('report-web-list-search')),
      'Batang Arau',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('report-web-empty')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('report-web-list-search')),
      'Kuranji',
    );
    await tester.pumpAndSettle();
    tester
        .widget<GestureDetector>(
          find.byKey(const Key('report-web-marker-hit-report-existing-2')),
        )
        .onTap!();
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Card>(
            find.descendant(
              of: find.byKey(const Key('report-web-card-report-existing-2')),
              matching: find.byType(Card),
            ),
          )
          .color,
      const Color(0xFFDCEEFF),
    );
    await tester.tap(
      find.byKey(const Key('report-web-detail-report-existing-2')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('report-web-detail-report-existing-2')),
      findsOneWidget,
    );
    expect(find.text('report-existing-2'), findsOneWidget);
    expect(find.text('Jalan Kuranji, Kota Padang'), findsOneWidget);
  });

  testWidgets(
    'error daftar dapat dicoba ulang dan keadaan kosong tidak direka',
    (tester) async {
      var attempts = 0;
      await showPage(
        tester,
        loader: () async {
          attempts++;
          if (attempts == 1) throw const ReportTransportException('offline');
          return const [];
        },
      );
      expect(find.byKey(const Key('report-web-load-error')), findsOneWidget);
      await tester.tap(find.byKey(const Key('report-web-retry')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-web-empty')), findsOneWidget);
      expect(find.text('Belum ada laporan tersedia.'), findsOneWidget);
      expect(
        find.byKey(const Key('report-web-marker-report-existing-1')),
        findsNothing,
      );
    },
  );

  testWidgets(
    'form Web mempertahankan field saat kirim gagal lalu menampilkan tanda terima server',
    (tester) async {
      final png = (await rootBundle.load('assets/images/logo_aplikasi.png'))
          .buffer
          .asUint8List();
      final sendGate = Completer<ReportSubmissionReceipt>();
      final submitter = _RecordingSubmitter(sendGate);
      final locationProvider = _FakeLocationProvider();
      var loads = 0;
      final submittedReport = FloodReport(
        id: 'report-${List.filled(32, 'a').join()}',
        location: 'Jalan Uji, Kota Padang',
        description: 'Kondisi genangan sintetis untuk tes Web.',
        occurredAt: DateTime(2026, 11, 2, 7, 30),
        reportedAt: recent,
        status: FloodReportStatus.pending,
        isSimulation: false,
        floodDepthCm: 18.5,
        latitude: -0.9471,
        longitude: 100.3543,
      );
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: ReportWebScreen(
            reportLoader: () async {
              loads++;
              return loads == 1 ? const [] : [submittedReport];
            },
            submitter: submitter,
            photoPicker: _FakePhotoPicker(png),
            eventTimePicker: (_, _) async => DateTime(2026, 11, 2, 7, 30),
            locationProvider: locationProvider,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('report-web-create')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-web-form-screen')), findsOneWidget);
      expect(find.byKey(const Key('report-web-form-scroll')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('report-location-input')),
        'Jalan Uji, Kota Padang',
      );
      await tester.ensureVisible(
        find.byKey(const Key('report-description-input')),
      );
      await tester.enterText(
        find.byKey(const Key('report-description-input')),
        'Kondisi genangan sintetis untuk tes Web.',
      );
      await tester.ensureVisible(find.byKey(const Key('report-photo-picker')));
      await tester.tap(find.byKey(const Key('report-photo-picker')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('report-event-time')));
      await tester.tap(find.byKey(const Key('report-event-time')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('report-depth-input')));
      await tester.enterText(
        find.byKey(const Key('report-depth-input')),
        '18,5',
      );
      tester
          .widget<OutlinedButton>(
            find.byKey(const Key('report-use-current-location')),
          )
          .onPressed!();
      await tester.pumpAndSettle();
      expect(locationProvider.calls, 1);

      final footerContact = find.byKey(
        const Key('report-web-form-footer-contacts'),
      );
      await tester.ensureVisible(footerContact);
      await tester.pumpAndSettle();
      expect(tester.getRect(footerContact).bottom, lessThanOrEqualTo(844));
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('report-submit')));
      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pump();
      expect(submitter.calls, 1);
      expect(
        tester
            .widget<FilledButton>(find.byKey(const Key('report-submit')))
            .onPressed,
        isNull,
      );
      sendGate.completeError(
        const ReportTransportException('Tidak dapat terhubung.'),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('report-submit-error')), findsOneWidget);
      expect(find.byKey(const Key('report-photo-preview')), findsOneWidget);
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const Key('report-location-input')),
            )
            .controller!
            .text,
        'Jalan Uji, Kota Padang',
      );

      await tester.tap(find.byKey(const Key('report-submit')));
      await tester.pumpAndSettle();
      expect(submitter.calls, 2);
      expect(submitter.location, 'Jalan Uji, Kota Padang');
      expect(submitter.description, 'Kondisi genangan sintetis untuk tes Web.');
      expect(submitter.depth, 18.5);
      expect(submitter.latitude, -0.9471);
      expect(submitter.longitude, 100.3543);
      expect(submitter.photoBytes, png);
      expect(find.byKey(const Key('report-web-saved-dialog')), findsOneWidget);
      expect(find.textContaining('ID: ${submittedReport.id}'), findsOneWidget);
      expect(find.textContaining('Status: Menunggu'), findsOneWidget);
      await tester.tap(find.byKey(const Key('report-web-saved-close')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(Key('report-web-card-${submittedReport.id}')),
        findsOneWidget,
      );
      expect(loads, 2);

      final newReportDetail = find.byKey(
        Key('report-web-detail-${submittedReport.id}'),
      );
      await tester.ensureVisible(newReportDetail);
      await tester.pumpAndSettle();
      await tester.tap(newReportDetail);
      await tester.pumpAndSettle();
      expect(find.text(submittedReport.id), findsOneWidget);
      expect(
        find.text('Kondisi genangan sintetis untuk tes Web.'),
        findsOneWidget,
      );
    },
  );
}

class _FakePhotoPicker implements ReportPhotoPicker {
  const _FakePhotoPicker(this.bytes);
  final Uint8List bytes;

  @override
  Future<ReportPhotoSelection?> pickImage() async =>
      ReportPhotoSelection(bytes: bytes, name: 'uji.png');
}

class _FakeLocationProvider implements AdminMapLocationProvider {
  int calls = 0;

  @override
  Future<LatLng> currentPosition() async {
    calls++;
    return const LatLng(-0.9471, 100.3543);
  }
}

class _RecordingSubmitter implements ReportSubmitter {
  _RecordingSubmitter(this.firstGate);
  final Completer<ReportSubmissionReceipt> firstGate;
  int calls = 0;
  String? location;
  String? description;
  Uint8List? photoBytes;
  DateTime? occurredAt;
  double? depth;
  double? latitude;
  double? longitude;

  @override
  Future<ReportSubmissionReceipt> sendReport({
    required String location,
    required String description,
    required Uint8List photoBytes,
    required String photoName,
    required DateTime occurredAt,
    double? floodDepthCm,
    double? latitude,
    double? longitude,
  }) {
    calls++;
    this.location = location;
    this.description = description;
    this.photoBytes = photoBytes;
    this.occurredAt = occurredAt;
    depth = floodDepthCm;
    this.latitude = latitude;
    this.longitude = longitude;
    if (calls == 1) return firstGate.future;
    return Future.value(
      ReportSubmissionReceipt(
        id: 'report-${List.filled(32, 'a').join()}',
        status: 'menunggu',
      ),
    );
  }
}
