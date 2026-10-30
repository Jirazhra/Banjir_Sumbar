import 'dart:convert';

import 'package:banjir_sumbar/models/volunteer_program.dart';
import 'package:banjir_sumbar/screens/admin_volunteer_screen.dart';
import 'package:banjir_sumbar/services/admin_auth_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('label sistem diterima berbeda dengan hasil seleksi', () {
    expect(volunteerStatusLabel('received'), 'Pendaftaran diterima sistem');
    expect(volunteerStatusLabel('accepted'), 'Lolos seleksi');
  });

  testWidgets('admin mengubah hasil final dengan alasan dan konfirmasi', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const id = 'vreg-aaaaaaaaaaaaaaaaaaaaaaaa';
    final token = List.filled(64, 'c').join();
    var status = 'accepted';
    var updates = 0;
    final history = <Map<String, Object?>>[
      {
        'previous_status': 'reviewing',
        'new_status': 'accepted',
        'changed_at': '2026-10-29 10:00:00',
        'reason': null,
        'admin_name': 'Admin Uji',
      },
    ];
    final mock = MockClient((request) async {
      expect(request.url.origin, 'http://127.0.0.1:8001');
      if (request.url.path.endsWith('/login.php')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'access_token': token,
            'admin': {
              'id': 2,
              'email': 'admin@example.test',
              'display_name': 'Admin Uji',
            },
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer $token');
      if (request.method == 'POST') {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['id'], id);
        expect(body['status'], 'reviewing');
        expect(body['reason'], 'Koreksi hasil seleksi');
        expect(body['confirm_final_change'], isTrue);
        updates++;
        status = 'reviewing';
        history.insert(0, {
          'previous_status': 'accepted',
          'new_status': 'reviewing',
          'changed_at': '2026-10-29 11:00:00',
          'reason': body['reason'],
          'admin_name': 'Admin Uji',
        });
        return http.Response(
          jsonEncode({'success': true, 'status': status}),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'success': true,
          'registration': {
            'id': id,
            'program_id': 'volunteer-bbbbbbbbbbbbbbbbbbbbbbbb',
            'program_title': 'Program Uji',
            'full_name': 'Pendaftar Uji',
            'whatsapp': '081234567890',
            'email': 'pendaftar@example.test',
            'domicile': 'Padang',
            'skills': '',
            'motivation': 'Ingin membantu kegiatan sosial.',
            'status': status,
            'created_at': '2026-10-29 09:00:00',
          },
          'status_history': history,
        }),
        200,
      );
    });
    addTearDown(mock.close);
    final client = AdminAuthClient(client: mock);
    await client.login(email: 'admin@example.test', password: 'test-password');

    await tester.pumpWidget(
      MaterialApp(
        home: AdminVolunteerRegistrationDetail(
          client: client,
          onSessionExpired: () {},
          id: id,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Lolos seleksi'), findsWidgets);
    await tester.scrollUntilVisible(
      find.byKey(const Key('admin-volunteer-status-select')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('admin-volunteer-status-select')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sedang ditinjau').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('admin-volunteer-status-reason')),
      'Koreksi hasil seleksi',
    );
    await tester.tap(find.byKey(const Key('admin-volunteer-status-save')));
    await tester.pumpAndSettle();
    expect(find.text('Ubah hasil seleksi final?'), findsOneWidget);
    await tester.tap(find.text('Konfirmasi perubahan'));
    await tester.pumpAndSettle();

    expect(updates, 1);
    expect(find.text('Sedang ditinjau'), findsWidgets);
    expect(
      find.textContaining('Alasan: Koreksi hasil seleksi'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Muat ulang'));
    await tester.pumpAndSettle();
    expect(find.text('Sedang ditinjau'), findsWidgets);
    expect(updates, 1);
  });
}
