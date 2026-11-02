import 'dart:convert';

import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:banjir_sumbar/services/activity_api_client.dart';
import 'package:banjir_sumbar/services/donation_api_client.dart';
import 'package:banjir_sumbar/services/volunteer_api_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const campaign = {
    'id': 'campaign-web-1', 'title': 'Bantuan warga', 'description': 'Kampanye API untuk bantuan warga terdampak.',
    'organizer': 'Relawan Sumbar', 'location': 'Kota Padang', 'total_verified_rupiah': 125000,
    'target_rupiah': 500000, 'status': 'published', 'starts_at': null, 'ends_at': null, 'image_url': null,
  };
  const program = {
    'id': 'program-web-1', 'title': 'Dapur umum', 'description': 'Bantu operasional dapur umum.',
    'location': 'Kota Padang', 'schedule': 'Jadwal sesuai koordinasi', 'tasks': 'Menyiapkan kebutuhan',
    'requirements': 'Bersedia bekerja bersama', 'registration_status': 'open', 'status': 'published',
    'organizer': 'Relawan Sumbar', 'image_url': null,
  };
  const activity = {
    'id': 'activity-web-1', 'title': 'Distribusi bantuan', 'summary': 'Ringkasan distribusi bantuan.',
    'content': 'Rincian kegiatan dari API.', 'location': 'Kota Padang', 'event_date': '2026-10-30T09:00:00Z',
    'source_name': 'Tim Lapangan', 'organizer': 'Relawan Sumbar', 'status': 'published', 'image_url': null,
  };

  testWidgets('Web menampilkan data API, tiga tab, shared shell, dan detail ID kegiatan', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var campaignLists = 0, programLists = 0, activityLists = 0;
    var programDetails = 0, activityDetails = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/donation-campaigns.php') campaignLists++;
      if (request.url.path == '/api/volunteer-programs.php') programLists++;
      if (request.url.path == '/api/activities.php') activityLists++;
      if (request.url.path == '/api/volunteer-programs/detail.php') programDetails++;
      if (request.url.path == '/api/activities/detail.php') activityDetails++;
      if (request.url.path == '/api/donation-campaigns.php') return http.Response(jsonEncode({'success': true, 'campaigns': [campaign]}), 200);
      if (request.url.path == '/api/volunteer-programs.php') return http.Response(jsonEncode({'success': true, 'programs': [program]}), 200);
      if (request.url.path == '/api/volunteer-programs/detail.php') return http.Response(jsonEncode({'success': true, 'program': program}), 200);
      if (request.url.path == '/api/activities.php') return http.Response(jsonEncode({'success': true, 'activities': [activity]}), 200);
      if (request.url.path == '/api/activities/detail.php') return http.Response(jsonEncode({'success': true, 'activity': activity}), 200);
      return http.Response(jsonEncode({'success': false}), 404);
    });
    await tester.pumpWidget(MaterialApp(home: DonationVolunteerWebScreen(
      donationApiClient: DonationApiClient(client: client, baseUrl: 'https://example.test'),
      volunteerApiClient: VolunteerApiClient(client: client, baseUrl: 'https://example.test'),
      activityApiClient: ActivityApiClient(client: client, baseUrl: 'https://example.test'),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('donation-web-sidebar-header')), findsOneWidget);
    expect(find.byKey(const Key('donation-web-footer')), findsOneWidget);
    expect(find.byKey(const Key('donation-web-tab-donation')), findsOneWidget);
    expect(find.byKey(const Key('donation-web-tab-volunteer')), findsOneWidget);
    expect(find.byKey(const Key('donation-web-tab-activities')), findsOneWidget);
    expect((campaignLists, programLists, activityLists), (1, 1, 1));
    expect(find.text('Bantuan warga'), findsOneWidget);
    expect(find.byKey(const Key('donation-web-featured-campaign-web-1')), findsOneWidget);
    expect(find.text('Gambar belum tersedia'), findsOneWidget);
    await tester.tap(find.byKey(const Key('donation-web-tab-volunteer')));
    await tester.pumpAndSettle();
    expect(find.text('Dapur umum'), findsOneWidget);
    expect(find.text('Gambar belum tersedia'), findsOneWidget);
    await tester.tap(find.text('Dapur umum'));
    await tester.pumpAndSettle();
    expect(find.text('Daftar volunteer'), findsOneWidget);
    expect(programDetails, 1);
    await tester.tap(find.text('Daftar volunteer'));
    await tester.pumpAndSettle();
    expect(find.text('Pilih KTP (opsional)'), findsOneWidget);
    expect(find.text('Saya menyetujui pemrosesan data untuk pendaftaran program ini.'), findsOneWidget);
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_back).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('donation-web-tab-activities')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lihat kegiatan'));
    await tester.pumpAndSettle();
    expect(find.text('Rincian kegiatan dari API.'), findsOneWidget);
    expect(activityDetails, 1);
    expect(tester.takeException(), isNull);
    client.close();
  });

  testWidgets('layar sempit memiliki empty state API yang dapat dicoba ulang', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var listRequests = 0;
    final client = MockClient((_) async { listRequests++; return http.Response(jsonEncode({'success': true, 'campaigns': [], 'programs': [], 'activities': []}), 200); });
    await tester.pumpWidget(MaterialApp(home: DonationVolunteerWebScreen(
      donationApiClient: DonationApiClient(client: client, baseUrl: 'https://example.test'),
      volunteerApiClient: VolunteerApiClient(client: client, baseUrl: 'https://example.test'),
      activityApiClient: ActivityApiClient(client: client, baseUrl: 'https://example.test'),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('donation-web-empty')), findsOneWidget);
    expect(find.text('Belum ada kampanye donasi aktif'), findsOneWidget);
    expect(find.text('Contoh'), findsNothing);
    expect(listRequests, 3);
    await tester.tap(find.byKey(const Key('donation-web-empty-retry')));
    await tester.pumpAndSettle();
    expect(listRequests, 4);
    await tester.ensureVisible(find.byKey(const Key('donation-web-tab-volunteer')));
    await tester.tap(find.byKey(const Key('donation-web-tab-volunteer')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('volunteer-web-empty')), findsOneWidget);
    expect(find.text('Belum ada program volunteer yang tersedia.'), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const Key('volunteer-web-empty')), matching: find.text('Muat ulang')));
    await tester.pumpAndSettle();
    expect(listRequests, 5);
    await tester.ensureVisible(find.byKey(const Key('donation-web-tab-activities')));
    await tester.tap(find.byKey(const Key('donation-web-tab-activities')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('activity-web-empty')), findsOneWidget);
    await tester.tap(find.descendant(of: find.byKey(const Key('activity-web-empty')), matching: find.text('Muat ulang')));
    await tester.pumpAndSettle();
    expect(listRequests, 6);
    await tester.ensureVisible(find.byKey(const Key('donation-web-footer-contacts')));
    expect(tester.getRect(find.byKey(const Key('donation-web-footer-contacts'))).bottom, lessThanOrEqualTo(844));
    expect(tester.takeException(), isNull);
    client.close();
  });
}
