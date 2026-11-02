import 'package:banjir_sumbar/screens/curah_hujan_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Widget smoke tests for the redesigned SITABA-based rainfall page.
// These tests do not assume the old ARR monitoring API contract.
void main() {
  testWidgets('shows the redesigned rainfall page and its main controls', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CurahHujanScreen()));
    // Do not pumpAndSettle: the real SITABA request is not mocked here.
    expect(find.text('Curah Hujan'), findsOneWidget);
    expect(find.text('Intensitas Curah Hujan'), findsOneWidget);
    expect(find.text('Hari Ini'), findsOneWidget);
    expect(find.text('Ekstrem'), findsOneWidget);
    expect(find.byKey(const Key('rainfall-search')), findsOneWidget);
    expect(find.byKey(const Key('rainfall-city-filter')), findsOneWidget);
    expect(find.byIcon(Icons.settings), findsOneWidget);
    expect(find.text('Gabungan'), findsNothing);
    expect(find.text('ARR'), findsNothing);
  });

  testWidgets('switches rainfall tabs and accepts a search query', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: CurahHujanScreen()));
    await tester.tap(find.text('Ekstrem'));
    await tester.pump();
    expect(find.text('Ekstrem'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('rainfall-search')),
      'Batang Kuranji',
    );
    await tester.pump();
    expect(find.text('Batang Kuranji'), findsOneWidget);

    await tester.tap(find.text('Hari Ini'));
    await tester.pump();
    expect(find.text('Hari Ini'), findsOneWidget);
  });
}
