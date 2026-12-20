import 'ayat_data.dart';
import 'pagination.dart';
import 'quran.dart';

/// Offline search over the 6236 ayat. Nothing leaves the phone.
///
/// Arabic is matched the way people type it: without diacritics, with a plain
/// alef instead of any hamza form, with ي instead of ى and ه instead of ة.
/// The words themselves are still the bundled Tanzil text; only the *index* is
/// normalised, never the text shown on the page.
String normalizeArabic(String input) {
  final out = StringBuffer();
  for (final r in input.runes) {
    if (r >= 0x064B && r <= 0x065F) continue; // harakat
    if (r >= 0x0610 && r <= 0x061A) continue; // small high marks
    if (r >= 0x06D6 && r <= 0x06ED) continue; // quranic annotation signs
    if (r == 0x0670) continue; // superscript alef
    if (r == 0x0640) continue; // tatweel
    var c = r;
    if (c == 0x0622 || c == 0x0623 || c == 0x0625 || c == 0x0671) {
      c = 0x0627; // alef
    } else if (c == 0x0649) {
      c = 0x064A; // alef maqsura -> ya
    } else if (c == 0x0629) {
      c = 0x0647; // ta marbuta -> ha
    } else if (c == 0x0624) {
      c = 0x0648; // waw with hamza -> waw
    } else if (c == 0x0626) {
      c = 0x064A; // ya with hamza -> ya
    }
    out.writeCharCode(c);
  }
  return out.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

class SearchHit {
  final Ayah ayah;
  final int page;
  const SearchHit(this.ayah, this.page);
}

/// Built once per app run, on first search: the normalised text of all 6236
/// ayat, in reading order.
class QuranSearchIndex {
  final List<Ayah> _ayat = <Ayah>[];
  final List<String> _flat = <String>[];
  bool _built = false;

  void build(QuranText quran) {
    if (_built) return;
    for (final s in quran.surahs) {
      for (var a = 1; a <= s.ayahs; a++) {
        final ayah = quran.at(s.index, a);
        _ayat.add(ayah);
        _flat.add(normalizeArabic(ayah.text));
      }
    }
    _built = true;
  }

  int get length => _ayat.length;

  /// Substring search, newest rules first: a query of one letter is refused
  /// because it matches most of the book and helps nobody.
  List<SearchHit> search(QuranText quran, String query, {int limit = 200}) {
    build(quran);
    final q = normalizeArabic(query);
    if (q.length < 2) return const <SearchHit>[];
    final hits = <SearchHit>[];
    for (var i = 0; i < _flat.length; i++) {
      if (_flat[i].contains(q)) {
        final a = _ayat[i];
        hits.add(SearchHit(a, pageOfAyah(a.surah, a.ayah)));
        if (hits.length >= limit) break;
      }
    }
    return hits;
  }
}
