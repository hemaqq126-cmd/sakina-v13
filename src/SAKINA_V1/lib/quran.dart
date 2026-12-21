import 'package:flutter/services.dart' show rootBundle;

import 'ayat_data.dart';

/// The mushaf, read from the two files bundled in `assets/quran/` and never
/// typed: `quran_uthmani.txt` is the Tanzil Project Uthmani text
/// (surah|ayah|text) and `quran-data.xml` is Tanzil's metadata (names, ayah
/// counts, Meccan/Medinan). Nothing here invents a letter, a name or a count.
class Surah {
  final int index;
  final String name;
  final int ayahs;
  final bool meccan;

  const Surah(this.index, this.name, this.ayahs, this.meccan);

  String get origin => meccan ? 'مكية' : 'مدنية';
}

/// One surah opened for reading: the basmala (when this surah has one shown
/// apart from the ayahs) and the ayahs themselves, numbered.
class OpenedSurah {
  final Surah surah;
  final String? basmala;
  final List<Ayah> ayahs;

  const OpenedSurah(this.surah, this.basmala, this.ayahs);
}

class QuranText {
  final List<Surah> surahs;
  final String basmala;
  final Map<int, List<String>> _ayahs;

  QuranText._(this.surahs, this.basmala, this._ayahs);

  /// Parses the two files. Pure, so the tests can hand it the repo copies.
  static QuranText parse(String text, String metadata) {
    final ayahs = <int, List<String>>{};
    for (final raw in text.split('\n')) {
      final line = raw.trimRight();
      if (line.isEmpty || line.startsWith('#')) continue;
      final first = line.indexOf('|');
      if (first < 0) continue;
      final second = line.indexOf('|', first + 1);
      if (second < 0) continue;
      final s = int.tryParse(line.substring(0, first));
      final a = int.tryParse(line.substring(first + 1, second));
      if (s == null || a == null) continue;
      (ayahs[s] ??= <String>[]).add(line.substring(second + 1));
    }

    final surahs = <Surah>[];
    final re = RegExp(
        r'<sura index="(\d+)" ayas="(\d+)" start="\d+" name="([^"]+)"[^>]*type="(\w+)"');
    for (final m in re.allMatches(metadata)) {
      surahs.add(Surah(
        int.parse(m.group(1)!),
        m.group(3)!,
        int.parse(m.group(2)!),
        m.group(4) == 'Meccan',
      ));
    }

    final basmala = (ayahs[1]?.isNotEmpty ?? false) ? ayahs[1]!.first : '';
    return QuranText._(surahs, basmala, ayahs);
  }

  static Future<QuranText> load() async {
    final text = await rootBundle.loadString('assets/quran/quran_uthmani.txt');
    final meta = await rootBundle.loadString('assets/quran/quran-data.xml');
    return parse(text, meta);
  }

  int get ayahCount => _ayahs.values.fold(0, (a, b) => a + b.length);

  Surah surah(int index) => surahs[index - 1];

  /// The stored text of one ayah, exactly as the file has it.
  String raw(int surah, int ayah) {
    final list = _ayahs[surah];
    if (list == null || ayah < 1 || ayah > list.length) {
      throw ArgumentError('no ayah $surah:$ayah');
    }
    return list[ayah - 1];
  }

  /// Whether the file carries the basmala glued to this surah's first ayah.
  /// It does for every surah except Al-Fatiha (where the basmala *is* ayah 1)
  /// and At-Tawba (which has none). Two surahs in this edition print the
  /// basmala with a shadda on the ba (95 and 97), so the comparison is made on
  /// the bare letters rather than on the diacritics.
  bool hasBasmalaPrefix(int surah) {
    if (surah == 1 || surah == 9) return false;
    final words = raw(surah, 1).split(' ');
    if (words.length <= 4) return false;
    return _bare(words.take(4).join(' ')) == _bare(basmala);
  }

  static String _bare(String s) => s
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
      .replaceAll('ٱ', 'ا')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا');

  /// Drops the four basmala words from the front of a first ayah.
  static String stripBasmala(String text) =>
      text.split(' ').skip(4).join(' ').trimLeft();

  /// Opens a surah for the reader. The basmala is lifted out of ayah 1 and
  /// returned separately so the page can centre it above the text; ayah
  /// numbering is untouched, and Al-Fatiha keeps the basmala as its ayah 1.
  OpenedSurah open(int index) {
    final s = surah(index);
    final list = _ayahs[index] ?? const <String>[];
    final out = <Ayah>[];
    String? bm;
    for (var i = 0; i < list.length; i++) {
      var text = list[i];
      if (i == 0 && hasBasmalaPrefix(index)) {
        bm = basmala;
        text = stripBasmala(text);
      }
      out.add(Ayah(index, i + 1, s.name, text));
    }
    return OpenedSurah(s, bm, out);
  }

  /// One ayah with its surah name, ready to show. Ayah 1 of a surah whose
  /// basmala is glued on has it stripped, so a card never shows the basmala
  /// twice and never shows it as part of the ayah.
  Ayah at(int s, int a) {
    var t = raw(s, a);
    if (a == 1 && hasBasmalaPrefix(s)) {
      t = stripBasmala(t);
    }
    return Ayah(s, a, surah(s).name, t);
  }

  /// The ayah of the day, resolved from the bundled text by reference. The
  /// list in `ayat_data.dart` holds references only; the words come from here.
  List<Ayah> get dailyAyat => <Ayah>[
        for (final ref in dailyRefs) at(ref.$1, ref.$2),
      ];
}
