import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/daily.dart';
import 'package:sakina/adhkar_data.dart';

void main() {
  test('streak counts back through consecutive days', () {
    final now = DateTime(2026, 12, 20);
    final days = <String, int>{
      Daily.key(DateTime(2026, 12, 20)): 40,
      Daily.key(DateTime(2026, 12, 19)): 12,
      Daily.key(DateTime(2026, 12, 18)): 3,
      Daily.key(DateTime(2026, 12, 16)): 9,
    };
    expect(Daily.streak(days, now), 3);
  });

  test('a day with nothing yet does not lose yesterday\'s streak', () {
    final now = DateTime(2026, 12, 20);
    final days = <String, int>{
      Daily.key(DateTime(2026, 12, 19)): 12,
      Daily.key(DateTime(2026, 12, 18)): 3,
    };
    expect(Daily.streak(days, now), 2);
  });

  test('week and month totals add the right days', () {
    final now = DateTime(2026, 12, 20);
    final days = <String, int>{};
    for (var i = 0; i < 40; i++) {
      days[Daily.key(DateTime(2026, 12, 20).subtract(Duration(days: i)))] = 10;
    }
    expect(Daily.totalBetween(days, DateTime(2026, 12, 14), now), 70);
    expect(Daily.totalBetween(days, DateTime(2026, 11, 21), now), 300);
    expect(Daily.lastDays(days, now, 7).length, 7);
    expect(Daily.activeDays(days, now, 30), 30);
  });

  test('the missed wird is what is left of yesterday', () {
    final now = DateTime(2026, 12, 20);
    final days = <String, int>{Daily.key(DateTime(2026, 12, 19)): 60};
    expect(Daily.missedYesterday(days, now, 100), 40);
    expect(Daily.missedYesterday(days, now, 50), 0);
  });

  test('the ayah of the day is stable within a day and moves on the next', () {
    final morning = DateTime(2026, 12, 20, 6);
    final night = DateTime(2026, 12, 20, 23, 59);
    expect(Daily.ayahIndexFor(morning, 36), Daily.ayahIndexFor(night, 36));
    expect(Daily.ayahIndexFor(morning, 36),
        isNot(Daily.ayahIndexFor(DateTime(2026, 12, 21, 6), 36)));
  });

  test('adhkar carry a real count and a source', () {
    expect(morningAdhkar, isNotEmpty);
    expect(eveningAdhkar, isNotEmpty);
    for (final item in [...morningAdhkar, ...eveningAdhkar]) {
      expect(item.text.trim(), isNotEmpty);
      expect(item.count, greaterThan(0));
      expect(item.source.trim(), isNotEmpty);
    }
  });
}
