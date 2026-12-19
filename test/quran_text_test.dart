import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/ayat_data.dart';

/// The bundled ayah text is copied out of the Tanzil file by reference, never
/// typed. This test re-reads that same file and checks every reference in the
/// daily list against it, so a wrong or missing reference breaks the build
/// instead of putting the wrong words on his screen.
void main() {
  test('every daily ayah matches the Tanzil source exactly', () {
    final file = File('ci/quran/quran_uthmani.txt');
    expect(file.existsSync(), isTrue,
        reason: 'the Tanzil source file must stay in the repo for this check');

    final verses = <String, String>{};
    for (final line in file.readAsLinesSync()) {
      final parts = line.split('|');
      if (parts.length < 3) continue;
      final s = int.tryParse(parts[0]);
      final a = int.tryParse(parts[1]);
      if (s == null || a == null) continue;
      verses['$s:$a'] = parts.sublist(2).join('|').trim();
    }
    expect(verses.length, greaterThan(6000), reason: 'the source should be the whole Quran');

    expect(dailyAyat, isNotEmpty);
    final seen = <String>{};
    for (final ayah in dailyAyat) {
      final ref = '${ayah.surah}:${ayah.ayah}';
      expect(verses.containsKey(ref), isTrue, reason: 'missing reference $ref');
      expect(ayah.text.trim(), verses[ref],
          reason: 'text of $ref does not match the source');
      expect(ayah.text.trim(), isNotEmpty, reason: '$ref is empty');
      expect(ayah.surahName.trim(), isNotEmpty, reason: 'surah name for $ref');
      expect(seen.add(ref), isTrue, reason: '$ref appears twice');
    }
  });

  test('the daily list has no very long ayah for a quiet card', () {
    for (final ayah in dailyAyat) {
      expect(ayah.text.length, lessThanOrEqualTo(200),
          reason: '${ayah.surah}:${ayah.ayah} is too long for the card');
    }
  });
}
