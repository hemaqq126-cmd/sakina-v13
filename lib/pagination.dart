import 'ayat_data.dart';
import 'mushaf_pages.dart';
import 'quran.dart';

/// The 604-page mushaf, resolved from Tanzil's page table.
///
/// Every boundary comes from `quran-data.xml` (see `mushaf_pages.dart`); this
/// file only does the arithmetic on it. The tests walk all 604 pages against
/// the bundled text, so a wrong boundary cannot pass unnoticed.
class PageRange {
  final int page;
  final int startSura, startAya, endSura, endAya;
  const PageRange(
      this.page, this.startSura, this.startAya, this.endSura, this.endAya);

  @override
  String toString() =>
      'page $page: $startSura:$startAya - $endSura:$endAya';
}

/// The page an ayah is printed on, 1..604. Binary search over the page table.
int pageOfAyah(int sura, int aya) {
  var lo = 0;
  var hi = mushafPageStarts.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    final p = mushafPageStarts[mid];
    if (p.sura < sura || (p.sura == sura && p.aya <= aya)) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo + 1;
}

/// Which juz' (1..30) an ayah falls in, from Tanzil's own juz table.
int juzOfAyah(int sura, int aya) {
  var lo = 0;
  var hi = mushafJuzStarts.length - 1;
  while (lo < hi) {
    final mid = (lo + hi + 1) >> 1;
    final j = mushafJuzStarts[mid];
    if (j.sura < sura || (j.sura == sura && j.aya <= aya)) {
      lo = mid;
    } else {
      hi = mid - 1;
    }
  }
  return lo + 1;
}

/// The juz' a page opens in (the juz' of the page's first ayah).
int juzOfPage(int page) {
  final p = mushafPageStarts[(page.clamp(1, mushafPageCount)) - 1];
  return juzOfAyah(p.sura, p.aya);
}

/// The first and last ayah printed on a page.
PageRange pageRangeOf(int page, QuranText quran) {
  if (page < 1 || page > mushafPageCount) {
    throw ArgumentError('no page $page');
  }
  final start = mushafPageStarts[page - 1];
  if (page == mushafPageCount) {
    final last = quran.surah(114);
    return PageRange(page, start.sura, start.aya, 114, last.ayahs);
  }
  final next = mushafPageStarts[page];
  // the ayah just before the next page's first one
  var s = next.sura;
  var a = next.aya - 1;
  if (a < 1) {
    s -= 1;
    a = quran.surah(s).ayahs;
  }
  return PageRange(page, start.sura, start.aya, s, a);
}

/// Every ayah on a page, in reading order, each one already stripped of the
/// basmala when the file glues it to ayah 1 (see [QuranText.at]).
List<Ayah> ayatOfPage(int page, QuranText quran) {
  final r = pageRangeOf(page, quran);
  final out = <Ayah>[];
  for (var s = r.startSura; s <= r.endSura; s++) {
    final from = s == r.startSura ? r.startAya : 1;
    final to = s == r.endSura ? r.endAya : quran.surah(s).ayahs;
    for (var a = from; a <= to; a++) {
      out.add(quran.at(s, a));
    }
  }
  return out;
}
