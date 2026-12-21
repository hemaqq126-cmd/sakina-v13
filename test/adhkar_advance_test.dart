import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina/adhkar_page.dart';
import 'package:sakina/adhkar_data.dart';

/// When a dhikr's count completes, the next dhikr comes up on its own.
void main() {
  testWidgets('completing a dhikr advances to the next one', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final done = <String, int>{};
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: AdhkarPage(
              done: done,
              onCount: (key, count, target) => setState(() => done[key] = count),
              onReset: () {},
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final first = morningAdhkar[0];
    expect(find.text(first.text), findsOneWidget);

    for (var i = 0; i < first.count; i++) {
      await tester.tap(find.text('دوس'));
      await tester.pump();
    }
    expect(find.text(first.text), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text(first.text), findsNothing);
    expect(find.text(morningAdhkar[1].text), findsOneWidget);
  });

  testWidgets('the last dhikr in the set does not run off the end',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final done = <String, int>{};
    final last = morningAdhkar.length - 1;
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: AdhkarPage(
              done: done,
              onCount: (key, count, target) => setState(() => done[key] = count),
              onReset: () {},
              initialList: 0,
              initialIndex: last,
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < morningAdhkar[last].count; i++) {
      await tester.tap(find.text('دوس'));
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pumpAndSettle();
    expect(find.text(morningAdhkar[last].text), findsOneWidget);
  });
}
