import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina/adhkar_page.dart';
import 'package:sakina/mushaf.dart';
import 'package:sakina/mushaf_sheet.dart';
import 'package:sakina/quran.dart';

/// Reproductions for the two v1.4.7 reports.
void main() {
  final quran = QuranText.parse(
    File('assets/quran/quran_uthmani.txt').readAsStringSync(),
    File('assets/quran/quran-data.xml').readAsStringSync(),
  );

  testWidgets('search results build without throwing', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: MushafSearchPage(quran: quran, palette: MushafPalette.cream),
      ),
    ));
    await tester.pump();
    final tf = find.byType(TextField);
    await tester.tap(tf);
    await tester.pump();
    await tester.enterText(tf, 'الرحمن');
    await tester.pump();
    // ignore: avoid_print
    print('exception after search: ${tester.takeException()}');
    await tester.pump();
    // ignore: avoid_print
    print('exception after pump: ${tester.takeException()}');
  });

  testWidgets('adhkar counter moves with the tap', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final done = <String, int>{};
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: AdhkarPage(
              done: done,
              onCount: (key, count, target) => setState(() {
                done[key] = count + 1;
              }),
              onReset: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final before = find.byType(Text).evaluate().map((e) {
      final t = e.widget as Text;
      return t.data ?? '';
    }).where((s) => s.contains('/') || s.contains('من')).toList();
    // ignore: avoid_print
    print('before: $before');
    await tester.tap(find.byType(AdhkarPage), warnIfMissed: false);
    await tester.pumpAndSettle();
    final after = find.byType(Text).evaluate().map((e) {
      final t = e.widget as Text;
      return t.data ?? '';
    }).where((s) => s.contains('/') || s.contains('من')).toList();
    // ignore: avoid_print
    print('after: $after');
  });
}
