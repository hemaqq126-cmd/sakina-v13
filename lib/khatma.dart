/// A khatma: the whole mushaf, 604 pages, finished in thirty days.
///
/// The share is worked out honestly. 604 does not divide by 30 — 20 a day
/// leaves four pages over — so the first four days carry 21 pages and the rest
/// carry 20, which adds up to exactly 604. If he misses a day the plan does not
/// silently drop it: the missed pages move into today, so the khatma still
/// lands on day thirty.
class KhatmaPortion {
  /// 0-based day of the plan. Clamped to the last day once the thirty are up.
  final int dayIndex;

  /// True when the thirty days have already passed.
  final bool overdue;

  final int startPage; // 1..604
  final int endPage; // 1..604
  final int target; // pages in today's portion
  final int behind; // pages he is behind the plain plan
  final int readPages; // the furthest page he has reached, 0..604

  const KhatmaPortion({
    required this.dayIndex,
    required this.overdue,
    required this.startPage,
    required this.endPage,
    required this.target,
    required this.behind,
    required this.readPages,
  });

  int get pages => endPage - startPage + 1;

  bool get finished => readPages >= Khatma.totalPages;

  /// How much of today's portion is done, 0..1.
  double get dayProgress {
    if (finished) return 1;
    final done = (readPages - startPage + 1).clamp(0, pages);
    return pages == 0 ? 0 : done / pages;
  }

  /// How much of the whole mushaf is done, 0..1.
  double get overall => (readPages / Khatma.totalPages).clamp(0.0, 1.0);
}

class Khatma {
  static const int totalPages = 604;
  static const int days = 30;

  /// Pages on day [index] of the plain plan: 21 for the first four days, 20 for
  /// the other twenty-six. 4×21 + 26×20 = 604.
  static int pagesOnDay(int index) => index < 4 ? 21 : 20;

  /// Pages the plain plan expects to be read by the end of day [dayIndex] - 1.
  static int dueBefore(int dayIndex) {
    var n = 0;
    for (var i = 0; i < dayIndex && i < days; i++) {
      n += pagesOnDay(i);
    }
    return n;
  }

  /// The first page of a day in the plain plan, for a plan with no misses.
  static int startPageOfDay(int index) => dueBefore(index) + 1;

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Which day of the plan [now] is. 0 on the start day.
  static int dayIndexFor(DateTime start, DateTime now) {
    final s = dateOnly(start);
    final n = dateOnly(now);
    return n.difference(s).inDays;
  }

  /// Today's portion, given where he actually is.
  static KhatmaPortion portion({
    required DateTime start,
    required DateTime now,
    required int lastPage,
  }) {
    final raw = dayIndexFor(start, now);
    final overdue = raw >= days;
    final dayIndex = raw.clamp(0, days - 1);
    final read = lastPage.clamp(0, totalPages);

    if (read >= totalPages) {
      return KhatmaPortion(
        dayIndex: dayIndex,
        overdue: overdue,
        startPage: totalPages,
        endPage: totalPages,
        target: 0,
        behind: 0,
        readPages: totalPages,
      );
    }

    final due = dueBefore(dayIndex);
    final behind = (due - read).clamp(0, totalPages);

    final startPage = read + 1;
    // the plain share, plus whatever he owes from the days that went by
    final target = pagesOnDay(dayIndex) + behind;
    final endPage = (startPage + target - 1).clamp(startPage, totalPages);

    return KhatmaPortion(
      dayIndex: dayIndex,
      overdue: overdue,
      startPage: startPage,
      endPage: endPage,
      target: endPage - startPage + 1,
      behind: behind,
      readPages: read,
    );
  }
}
