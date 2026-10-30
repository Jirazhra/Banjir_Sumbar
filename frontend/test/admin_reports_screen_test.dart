import 'dart:convert';

import 'package:banjir_sumbar/screens/admin_reports_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('filter, pencarian, konfirmasi, dan pembaruan laporan admin', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final token = List.filled(64, 'c').join();
    var updates = 0;
    final records = [
      {
        'id': 'report-pending-1',
        'location': 'Kota Padang',
        'description': 'Genangan terlihat di jalan utama.',
        'occurred_at': '2026-10-26T09:00:00+07:00',
        'flood_depth_cm': 12,
        'status': 'menunggu',
        'reported_at': '2026-10-26T10:00:00+07:00',
        'photo_url': '/api/report-photo.php?id=report-pending-1',
      },
      {
        'id': 'report-pending-4',
        'location': 'Kota Solok',
        'description': 'Genangan bertahan di sekitar perumahan.',
        'occurred_at': '2026-10-23T09:00:00+07:00',
        'flood_depth_cm': 6,
        'status': 'menunggu',
        'reported_at': '2026-10-23T10:00:00+07:00',
        'photo_url': '/api/report-photo.php?id=report-pending-4',
      },
      {
        'id': 'report-verified-2',
        'location': 'Kota Bukittinggi',
        'description': 'Air sudah surut dari badan jalan.',
        'occurred_at': '2026-10-25T09:00:00+07:00',
        'flood_depth_cm': null,
        'status': 'terverifikasi',
        'reported_at': '2026-10-25T10:00:00+07:00',
        'photo_url': '/api/report-photo.php?id=report-verified-2',
      },
      {
        'id': 'report-rejected-3',
        'location': 'Kota Pariaman',
        'description': 'Data lokasi belum dapat dipastikan.',
        'occurred_at': '2026-10-24T09:00:00+07:00',
        'flood_depth_cm': null,
        'status': 'ditolak',
        'reported_at': '2026-10-24T10:00:00+07:00',
        'photo_url': '/api/report-photo.php?id=report-rejected-3',
      },
    ];
    final mock = MockClient((request) async {
      if (request.url.path.endsWith('/login.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'access_token': token,
            'admin': {
              'id': 9,
              'email': 'admin@example.com',
              'display_name': 'Admin Uji',
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer $token');
      if (request.method == 'GET') {
        return http.Response(
          jsonEncode({'success': true, 'reports': records}),
          200,
        );
      }
      updates++;
      expect(request.url.path, '/api/admin/reports/status.php');
      final body = jsonDecode(request.body) as Map;
      final status = body['status'] as String;
      final id = body['report_id'] as String;
      if (status == 'ditolak') {
        expect(
          body['rejection_reason'],
          'Data lokasi tidak dapat diverifikasi.',
        );
      }
      records.singleWhere((row) => row['id'] == id)['status'] = status;
      return http.Response(
        jsonEncode({
          'success': true,
          'report': {'id': id, 'status': status},
        }),
        200,
      );
    });
    addTearDown(mock.close);
    final client = AdminAuthClient(client: mock);
    await client.login(email: 'admin@example.com', password: 'password-test');

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AdminReportsScreen(client: client, onSessionExpired: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('admin-report-card-report-pending-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-verified-2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-rejected-3')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-pending-4')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('admin-filter-verified')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-verified')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('admin-report-card-report-verified-2')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-pending-1')),
      findsNothing,
    );
    await tester.ensureVisible(find.byKey(const Key('admin-filter-rejected')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-rejected')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('admin-report-card-report-rejected-3')),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('admin-filter-pending')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-filter-pending')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('admin-report-card-report-pending-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-verified-2')),
      findsNothing,
    );
    expect(
      find.byKey(const Key('admin-report-card-report-pending-4')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const Key('admin-report-search')),
      'Padang',
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('admin-report-card-report-pending-1')),
      findsOneWidget,
    );

    await tester.tap(
      find.byKey(const Key('admin-report-card-report-pending-1')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kota Padang'), findsOneWidget);
    expect(find.text('12 cm'), findsOneWidget);
    await tester.tap(find.byKey(const Key('admin-verify-report')));
    await tester.pumpAndSettle();
    expect(updates, 0);
    await tester.tap(find.byKey(const Key('admin-confirm-verify')));
    await tester.pumpAndSettle();
    expect(updates, 1);
    expect(find.text('Terverifikasi'), findsOneWidget);

    await tester.tap(find.byKey(const Key('admin-report-detail-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('admin-report-card-report-pending-4')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-reject-report')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('admin-confirm-reject')));
    await tester.pumpAndSettle();
    expect(find.text('Alasan minimal 5 karakter.'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('admin-rejection-reason')),
      'Data lokasi tidak dapat diverifikasi.',
    );
    await tester.tap(find.byKey(const Key('admin-confirm-reject')));
    await tester.pumpAndSettle();
    expect(updates, 2);
    expect(find.text('Ditolak'), findsOneWidget);
  });
}
