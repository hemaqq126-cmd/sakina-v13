import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/khatma.dart';

/// The khatma is the promise on the home card: the whole mushaf, 604 pages,
/// finished in thirty days. These tests pin the arithmetic so the card can
/// never quietly promise a plan that does not add up.
void main() {
  final start = DateTime(2026, 12, 20);

  test('thirty days of shares add up to exactly 604 pages', () {
    var total = 0;
    for (var i = 0; i < Khatma.days; i++) {
      total += Khatma.pagesOnDay(i);
    }
    expect(total, 604);
    // the remainder is spread over the first four days, not dumped on one
    expect(Khatma.pagesOnDay(0), 21);
    expect(Khatma.pagesOnDay(3), 21);
    expect(Khatma.pagesOnDay(4), 20);
    expect(Khatma.pagesOnDay(29), 20);
  });

  test('the plain plan walks the book with no gap and no overlap', () {
    var expectedStart = 1;
    for (var i = 0; i < Khatma.days; i++) {
      expect(Khatma.startPageOfDay(i), expectedStart, reason: 'day $i');
      expectedStart += Khatma.pagesOnDay(i);
    }
    expect(expectedStart, 605, reason: 'the day after the last ends at 604');
  });

  test('day one of a fresh khatma is pages 1 to 21', () {
    final p = Khatma.portion(start: start, now: start, lastPage: 0);
    expect(p.dayIndex, 0);
    expect(p.startPage, 1);
    expect(p.endPage, 21);
    expect(p.pages, 21);
    expect(p.behind, 0);
    expect(p.dayProgress, 0);
    expect(p.finished, isFalse);
  });

  test('the fifth day starts at page 85, after four days of 21', () {
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 4)), lastPage: 84);
    expect(p.dayIndex, 4);
    expect(p.startPage, 85);
    expect(p.endPage, 104);
    expect(p.pages, 20);
    expect(p.behind, 0);
  });

  test('a missed day moves its pages into today, it does not vanish', () {
    // he read nothing for the first five days: 104 pages are due, 0 read
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 5)), lastPage: 0);
    expect(p.behind, 104);
    expect(p.startPage, 1);
    expect(p.pages, 20 + 104);
    expect(p.endPage, 124);
  });

  test('reading ahead does not inflate today, it just moves the window', () {
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 5)), lastPage: 200);
    expect(p.behind, 0);
    expect(p.startPage, 201);
    expect(p.pages, 20);
    expect(p.endPage, 220);
  });

  test('the portion never runs past page 604', () {
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 29)), lastPage: 600);
    expect(p.startPage, 601);
    expect(p.endPage, 604);
    expect(p.pages, 4);
    expect(p.dayProgress, 0);
  });

  test('a finished khatma reads as finished, with no page to open', () {
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 10)), lastPage: 604);
    expect(p.finished, isTrue);
    expect(p.overall, 1);
    expect(p.dayProgress, 1);
  });

  test('past the thirtieth day the plan is overdue but still finishes', () {
    final p = Khatma.portion(
        start: start, now: start.add(const Duration(days: 35)), lastPage: 300);
    expect(p.overdue, isTrue);
    expect(p.dayIndex, 29);
    expect(p.startPage, 301);
    expect(p.endPage, 604);
    expect(p.pages, 304);
  });

  test('the day counter follows the calendar, not the clock', () {
    expect(
        Khatma.dayIndexFor(start, DateTime(2026, 12, 20, 23, 59)), 0);
    expect(Khatma.dayIndexFor(start, DateTime(2026, 12, 21, 0, 1)), 1);
    expect(Khatma.dayIndexFor(start, DateTime(2026, 12, 19)), -1);
  });
}
