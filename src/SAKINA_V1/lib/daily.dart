/// Day bookkeeping for the wird, the stats and the ayah of the day.
///
/// Everything here is pure: it takes the stored day map and a `now`, so the
/// tests can walk weeks and months without touching the clock.
class Daily {
  /// The key a day is stored under: yyyy-mm-dd in the user's own timezone.
  static String key(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static int countOn(Map<String, int> days, DateTime d) => days[key(d)] ?? 0;

  /// Consecutive days with dhikr, counting back from today (or from yesterday
  /// when today is still empty, so the streak is not lost at midnight).
  static int streak(Map<String, int> days, DateTime now) {
    var n = 0;
    var d = DateTime(now.year, now.month, now.day);
    if (countOn(days, d) == 0) d = d.subtract(const Duration(days: 1));
    while (countOn(days, d) > 0 && n < 4000) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Total dhikr between two days, both ends included.
  static int totalBetween(Map<String, int> days, DateTime from, DateTime to) {
    var total = 0;
    var d = DateTime(from.year, from.month, from.day);
    final end = DateTime(to.year, to.month, to.day);
    while (!d.isAfter(end)) {
      total += countOn(days, d);
      d = d.add(const Duration(days: 1));
    }
    return total;
  }

  /// The last [n] days ending today, oldest first: what the week and month
  /// bars are drawn from.
  static List<int> lastDays(Map<String, int> days, DateTime now, int n) {
    final out = <int>[];
    final today = DateTime(now.year, now.month, now.day);
    for (var i = n - 1; i >= 0; i--) {
      out.add(countOn(days, today.subtract(Duration(days: i))));
    }
    return out;
  }

  /// How many of the last [n] days had any dhikr at all.
  static int activeDays(Map<String, int> days, DateTime now, int n) =>
      lastDays(days, now, n).where((v) => v > 0).length;

  /// The wird shortfall from yesterday, so today's screen can say what he
  /// missed instead of hiding it.
  static int missedYesterday(Map<String, int> days, DateTime now, int target) {
    final yesterday = DateTime(now.year, now.month, now.day)
        .subtract(const Duration(days: 1));
    final done = countOn(days, yesterday);
    return done >= target ? 0 : target - done;
  }

  /// Which ayah today gets. Same all day, walks the list in order, and only
  /// comes back round when the list is exhausted.
  static int ayahIndexFor(DateTime now, int count) {
    if (count <= 0) return 0;
    final day = DateTime(now.year, now.month, now.day);
    final days = day.difference(DateTime(2026, 1, 1)).inDays;
    return days % count;
  }
}
