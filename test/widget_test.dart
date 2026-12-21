import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sakina/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('SAKINA opens its Arabic home screen', (tester) async {
    await tester.pumpWidget(const SakinaApp());
    // the launch splash holds for 1.5s, then hands over to the app
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('تذكير'), findsOneWidget);
    expect(find.text('الصلاة الجاية'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('home shows the next prayer and the five times', (tester) async {
    await tester.pumpWidget(const SakinaApp());
    // the launch splash holds for 1.5s, then hands over to the app
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('الصلاة الجاية'), findsOneWidget);
    expect(find.text('وِرد اليوم'), findsOneWidget);
    for (final name in ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء']) {
      expect(find.text(name), findsWidgets);
    }
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tasbeeh counter increments on touch', (tester) async {
    await tester.pumpWidget(const SakinaApp());
    // the launch splash holds for 1.5s, then hands over to the app
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('السبحة').last);
    await tester.pump(const Duration(milliseconds: 60));
    final counter = find.byKey(const Key('counter'));
    expect(tester.widget<Text>(counter).data, '0');
    await tester.tap(find.byKey(const Key('counter')));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.widget<Text>(find.byKey(const Key('counter'))).data, '1');
    await tester.pumpWidget(const SizedBox());
  });
}
