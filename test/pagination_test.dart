import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/mushaf_pages.dart';
import 'package:sakina/pagination.dart';
import 'package:sakina/quran.dart';
import 'package:sakina/quran_search.dart';

/// The 604 pages, proved against the same two files that ship in the app.
///
/// The boundaries come from Tanzil's `quran-data.xml`, but nothing here trusts
/// them: the tests walk every page and check that all 6236 ayat appear once, in
/// reading order, with no gap and no duplicate, that the first page is
/// Al-Fatiha entire and the last page ends on 114:6.
void main() {
  final quran = QuranText.parse(
    File('assets/quran/quran_uthmani.txt').readAsStringSync(),
    File('assets/quran/quran-data.xml').readAsStringSync(),
  );

  List<String> allAyahs() {
    final out = <String>[];
    for (var p = 1; p <= mushafPageCount; p++) {
      for (final a in ayatOfPage(p, quran)) {
        out.add('${a.surah}:${a.ayah}');
      }
    }
    return out;
  }

  test('the page table has 604 pages and starts where a mushaf starts', () {
    expect(mushafPageCount, 604);
    expect(mushafPageStarts.length, 604);
    expect(mushafPageStarts.first.sura, 1);
    expect(mushafPageStarts.first.aya, 1);
    // every page start comes after the one before it
    for (var i = 1; i < mushafPageStarts.length; i++) {
      final prev = mushafPageStarts[i - 1];
      final cur = mushafPageStarts[i];
      final inOrder = cur.sura > prev.sura ||
          (cur.sura == prev.sura && cur.aya > prev.aya);
      expect(inOrder, isTrue,
          reason: 'page ${i + 1} starts at ${cur.sura}:${cur.aya}, '
              'which is not after page $i at ${prev.sura}:${prev.aya}');
    }
  });

  test('page 1 is Al-Fatiha, all seven ayat', () {
    final r = pageRangeOf(1, quran);
    expect(r.startSura, 1);
    expect(r.startAya, 1);
    expect(r.endSura, 1);
    expect(r.endAya, 7);
  });

  test('the last page ends on 114:6', () {
    final r = pageRangeOf(604, quran);
    expect(r.endSura, 114);
    expect(r.endAya, 6);
    expect(r.startSura, 112);
    expect(r.startAya, 1);
  });

  test('every ayah appears exactly once, in reading order, across 604 pages',
      () {
    final seen = allAyahs();
    final expected = <String>[
      for (var s = 1; s <= 114; s++)
        for (var a = 1; a <= quran.surah(s).ayahs; a++) '$s:$a',
    ];
    expect(seen.length, 6236, reason: 'the book has 6236 ayat');
    expect(seen.toSet().length, seen.length, reason: 'an ayah is duplicated');
    expect(seen, expected,
        reason: 'the pages must cover the whole book in order, with no gap');
  });

  test('no page is empty and no page runs backwards', () {
    for (var p = 1; p <= mushafPageCount; p++) {
      final r = pageRangeOf(p, quran);
      final ayat = ayatOfPage(p, quran);
      expect(ayat, isNotEmpty, reason: 'page $p has no ayahs');
      final inOrder = r.endSura > r.startSura ||
          (r.endSura == r.startSura && r.endAya >= r.startAya);
      expect(inOrder, isTrue, reason: 'page $p ends before it starts: $r');
      if (p > 1) {
        final prev = pageRangeOf(p - 1, quran);
        final contiguous = r.startSura == prev.endSura &&
                r.startAya == prev.endAya + 1 ||
            (r.startSura == prev.endSura + 1 &&
                r.startAya == 1 &&
                prev.endAya == quran.surah(prev.endSura).ayahs);
        expect(contiguous, isTrue,
            reason: 'page $p starts at ${r.startSura}:${r.startAya} but page '
                '${p - 1} ended at ${prev.endSura}:${prev.endAya}');
      }
    }
  });

  test('pageOfAyah sends every ayah back to the page it was read on', () {
    for (var p = 1; p <= mushafPageCount; p++) {
      for (final a in ayatOfPage(p, quran)) {
        expect(pageOfAyah(a.surah, a.ayah), p,
            reason: '${a.surah}:${a.ayah} is on page $p');
      }
    }
  });

  test('a page that starts a surah carries it, and the basmala is never twice',
      () {
    // page 2 starts Al-Baqarah: the basmala is shown above, not inside 2:1
    final first = ayatOfPage(2, quran).first;
    expect(first.surah, 2);
    expect(first.ayah, 1);
    expect(quran.hasBasmalaPrefix(2), isTrue);
    expect(first.text.contains(quran.basmala), isFalse,
        reason: 'the basmala is lifted out of ayah 1 for the page header');
    expect(first.text.trim().isNotEmpty, isTrue);

    // the last page opens three surahs at once
    final starts = ayatOfPage(604, quran).where((a) => a.ayah == 1).toList();
    expect(starts.map((a) => a.surah).toList(), <int>[112, 113, 114]);
    // Al-Fatiha keeps its basmala as ayah 1, At-Tawba has none
    expect(quran.hasBasmalaPrefix(1), isFalse);
    expect(quran.hasBasmalaPrefix(9), isFalse);
  });

  test('search finds the word with or without diacritics', () {
    final index = QuranSearchIndex();
    final withMarks = index.search(quran, 'ٱلرَّحْمَٰن');
    final plain = index.search(quran, 'الرحمن');
    expect(plain, isNotEmpty);
    expect(plain.length, withMarks.length,
        reason: 'the index is normalised, so both spellings must agree');
    expect(plain.any((h) => h.ayah.surah == 55 && h.ayah.ayah == 1), isTrue,
        reason: 'Ar-Rahman 55:1 must be found');
    // the page a hit reports is the page it is printed on
    for (final h in plain.take(5)) {
      expect(h.page, pageOfAyah(h.ayah.surah, h.ayah.ayah));
    }
  });

  test('a one-letter query is refused instead of returning half the book', () {
    final index = QuranSearchIndex();
    expect(index.search(quran, 'ا'), isEmpty);
    expect(index.search(quran, '  '), isEmpty);
  });

  group('juz', juzTests);

  test('normalisation strips marks and folds the letter forms', () {
    expect(normalizeArabic('ٱلرَّحْمَٰنِ'), normalizeArabic('الرحمن'));
    expect(normalizeArabic('مُوسَىٰ'), normalizeArabic('موسي'));
    expect(normalizeArabic('صَلَوٰة'), normalizeArabic('صلوه'));
  });
}

/// The juz' in the reader header comes from Tanzil's juz table, never from a
/// hand-written list, so these tests walk it against the pages.
void juzTests() {
  final quran = QuranText.parse(
    File('assets/quran/quran_uthmani.txt').readAsStringSync(),
    File('assets/quran/quran-data.xml').readAsStringSync(),
  );

  test('there are 30 juz, starting where a mushaf starts', () {
    expect(mushafJuzStarts.length, 30);
    expect(mushafJuzStarts.first.sura, 1);
    expect(mushafJuzStarts.first.aya, 1);
    expect(mushafJuzStarts.last.sura, 78);
    expect(mushafJuzStarts.last.aya, 1);
  });

  test('every ayah lands in a juz, and the juz never goes backwards', () {
    var last = 0;
    for (var s = 1; s <= 114; s++) {
      for (var a = 1; a <= quran.surah(s).ayahs; a++) {
        final j = juzOfAyah(s, a);
        expect(j, inInclusiveRange(1, 30), reason: '$s:$a');
        expect(j, greaterThanOrEqualTo(last), reason: '$s:$a went backwards');
        last = j;
      }
    }
    expect(last, 30);
  });

  test('page 9 is juz 1, and the boundaries are the printed ones', () {
    expect(juzOfPage(9), 1);
    expect(juzOfPage(1), 1);
    expect(juzOfAyah(2, 142), 2);
    expect(juzOfPage(22), 2);
    expect(juzOfPage(21), 1);
    expect(juzOfPage(604), 30);
  });

  test('the juz on a page is the juz of its first ayah', () {
    for (var p = 1; p <= mushafPageCount; p++) {
      final first = ayatOfPage(p, quran).first;
      expect(juzOfPage(p), juzOfAyah(first.surah, first.ayah),
          reason: 'page $p');
    }
  });

  test('the juz changes exactly 29 times across the 604 pages', () {
    var changes = 0;
    var last = juzOfPage(1);
    for (var p = 2; p <= mushafPageCount; p++) {
      final j = juzOfPage(p);
      expect(j, greaterThanOrEqualTo(last));
      if (j != last) changes++;
      last = j;
    }
    expect(changes, 29);
  });
}
