import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/audio.dart';
import 'package:sakina/quran.dart';
import 'package:sakina/tafsir.dart';

/// The tafsir, the translation and the recitation links, checked against the
/// same Quran the app ships.
///
/// The rule this pins: every one of the 6236 ayat has a tafsir and a
/// translation under its own key, nothing is off by one, and the audio path is
/// built the same way for the first, a middle and the last ayah.
void main() {
  final quran = QuranText.parse(
    File('assets/quran/quran_uthmani.txt').readAsStringSync(),
    File('assets/quran/quran-data.xml').readAsStringSync(),
  );
  final tafsirRaw = jsonDecode(
      File('assets/quran/tafsir_ar.json').readAsStringSync()) as Map<String, dynamic>;
  final transRaw = jsonDecode(File('assets/quran/translation_en.json')
      .readAsStringSync()) as Map<String, dynamic>;

  final allRefs = <String>[
    for (var s = 1; s <= 114; s++)
      for (var a = 1; a <= quran.surah(s).ayahs; a++) '$s:$a',
  ];

  test('every ayah has a tafsir and a translation, and nothing else exists', () {
    expect(allRefs.length, 6236);
    expect(tafsirRaw.length, 6236, reason: 'tafsir key count');
    expect(transRaw.length, 6236, reason: 'translation key count');
    for (final ref in allRefs) {
      expect(tafsirRaw.containsKey(ref), isTrue, reason: 'no tafsir for $ref');
      expect(transRaw.containsKey(ref), isTrue, reason: 'no translation for $ref');
    }
    // and no key points at an ayah that does not exist
    for (final ref in tafsirRaw.keys) {
      expect(allRefs.contains(ref), isTrue, reason: 'tafsir has stray key $ref');
    }
    for (final ref in transRaw.keys) {
      expect(allRefs.contains(ref), isTrue,
          reason: 'translation has stray key $ref');
    }
  });

  test('no field is empty', () {
    var emptyTafsir = 0;
    var emptyTranslation = 0;
    for (final ref in allRefs) {
      if ((tafsirRaw[ref] as String).trim().isEmpty) emptyTafsir++;
      if ((transRaw[ref] as String).trim().isEmpty) emptyTranslation++;
    }
    expect(emptyTafsir, 0);
    expect(emptyTranslation, 0);
  });

  test('known ayat read as their source does', () {
    // Al-Fatiha: the tafsir opens by naming the surah
    expect((tafsirRaw['1:1'] as String).contains('الفاتحة'), isTrue);
    // Al-Ikhlas
    expect((tafsirRaw['112:1'] as String).contains('الإخلاص'), isTrue);
    // the last ayah of the book, in both fields
    expect((tafsirRaw['114:6'] as String).contains('الجن'), isTrue);
    expect((transRaw['114:6'] as String).toLowerCase().contains('jinn'), isTrue);
    // Pickthall's opening line
    expect((transRaw['1:1'] as String).toLowerCase().contains('merciful'), isTrue);
    // Ayat al-Kursi is a single ayah in the translation, not split
    expect((transRaw['2:255'] as String).length, greaterThan(200));
  });

  test('the tafsir is keyed by the same ayah the page shows', () {
    // page 2 opens Al-Baqarah; its first ayah must have a tafsir of its own
    final a = quran.at(2, 1);
    expect(a.ayah, 1);
    expect((tafsirRaw['2:1'] as String).trim(), isNotEmpty);
    // and the tafsir for 2:2 is not the tafsir for 2:1
    expect(tafsirRaw['2:1'], isNot(tafsirRaw['2:2']));
  });

  test('the Tafsir class answers through the same keys', () {
    final t = Tafsir()
      ..useForTest(
        arabic: tafsirRaw.map((k, v) => MapEntry(k, v as String)),
        english: transRaw.map((k, v) => MapEntry(k, v as String)),
      );
    expect(t.arabicCount, 6236);
    expect(t.englishCount, 6236);
    expect(t.arabic(1, 1), isNotNull);
    expect(t.english(114, 6), isNotNull);
    expect(t.arabic(115, 1), isNull, reason: 'no such surah');
  });

  test('the recitation link is built right for the first, a middle and the '
      'last ayah', () {
    expect(Recitation.ayahUrl(1, 1),
        'https://everyayah.com/data/Minshawy_Murattal_128kbps/001001.mp3');
    expect(Recitation.ayahUrl(2, 255),
        'https://everyayah.com/data/Minshawy_Murattal_128kbps/002255.mp3');
    expect(Recitation.ayahUrl(114, 6),
        'https://everyayah.com/data/Minshawy_Murattal_128kbps/114006.mp3');
    expect(Recitation.ayahUrl(9, 1),
        'https://everyayah.com/data/Minshawy_Murattal_128kbps/009001.mp3');
    expect(Recitation.surahUrl(1), 'https://server8.mp3quran.net/minsh/001.mp3');
    expect(Recitation.surahUrl(114), 'https://server8.mp3quran.net/minsh/114.mp3');
    expect(Recitation.reciterName, 'المنشاوي');
  });
}
