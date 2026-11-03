import 'package:banjir_sumbar/models/important_contact.dart';
import 'package:banjir_sumbar/screens/home_web_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shell Web responsif menampilkan kontak dan footer', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: ContactWebScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('contact-web-screen')), findsOneWidget);
    expect(find.byKey(const Key('contact-web-open-menu')), findsOneWidget);
    expect(find.byKey(const Key('contact-web-footer')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('contact-web-scroll')),
        matching: find.byKey(const Key('contact-web-page-title')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('contact-web-footer')),
        matching: find.byKey(const Key('contact-web-footer-title')),
      ),
      findsOneWidget,
    );
    expect(find.text('Darurat'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Media Sosial'), findsOneWidget);
    for (final contact in ImportantContactDirectory.contacts) {
      expect(find.byKey(Key('contact-web-${contact.id}')), findsOneWidget);
    }
    final footerRect = tester.getRect(
      find.byKey(const Key('contact-web-footer')),
    );
    expect(footerRect.bottom, lessThanOrEqualTo(844));
    expect(tester.takeException(), isNull);
  });

  testWidgets('pencarian shell meneruskan tujuan Kontak Penting', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final destinations = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: ContactWebScreen(onNavigate: destinations.add),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('contact-web-search')),
      'Kontak penting',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(destinations, ['Kontak Penting']);
  });

  testWidgets('aksi kontak Web mempertahankan fallback salin', (tester) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    const platform = SystemChannels.platform;
    final copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(launcher, (call) async => false);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add((call.arguments as Map)['text'] as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(launcher, null),
    );
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(platform, null),
    );

    await tester.pumpWidget(const MaterialApp(home: ContactWebScreen()));
    await tester.pumpAndSettle();
    final contact = find.byKey(const Key('contact-web-pcc-112-padang'));
    await tester.ensureVisible(contact);
    await tester.tap(contact);
    await tester.pumpAndSettle();
    expect(
      find.text('Aplikasi untuk membuka kontak ini tidak tersedia.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Salin').last);
    await tester.pumpAndSettle();
    expect(copied, ['112']);
  });
}
