import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/ayat_data.dart';
import 'package:sakina/quran.dart';

/// The mushaf is bundled as data, never typed. These tests re-read the same two
/// files that ship in the app and prove the reader against them: every surah
/// present, every ayah count agreeing with Tanzil's metadata, every surah
/// opening on its own first ayah, and the basmala handled the same way every
/// time. If any of this drifts, the build fails instead of showing him the
/// wrong words.
void main() {
  final textFile = File('assets/quran/quran_uthmani.txt');
  final metaFile = File('assets/quran/quran-data.xml');

  QuranText load() => QuranText.parse(
        textFile.readAsStringSync(),
        metaFile.readAsStringSync(),
      );

  test('the bundled files are the ones that ship', () {
    expect(textFile.existsSync(), isTrue,
        reason: 'the Tanzil text must live in assets/quran/ so the app reads it');
    expect(metaFile.existsSync(), isTrue,
        reason: 'the Tanzil metadata must live in assets/quran/ too');
    // The dev copy under ci/ is what the generator scripts read; the shipped
    // copy is the one the app reads. They must not drift apart.
    final ci = File('ci/quran/quran_uthmani.txt');
    if (ci.existsSync()) {
      expect(textFile.readAsStringSync(), ci.readAsStringSync(),
          reason: 'assets/quran and ci/quran copies of the text differ');
    }
  });

  test('all 114 surahs are there, with the counts Tanzil gives', () {
    final q = load();
    expect(q.surahs.length, 114);
    expect(q.surahs.first.name, isNotEmpty);
    expect(q.surahs.first.ayahs, 7);
    for (final s in q.surahs) {
      final count = q.open(s.index).ayahs.length;
      expect(count, s.ayahs, reason: 'surah ${s.index} (${s.name}) has $count ayahs, metadata says ${s.ayahs}');
    }
    expect(q.ayahCount, 6236);
  });

  test('every surah opens on its own first ayah, numbered from one', () {
    final q = load();
    for (final s in q.surahs) {
      final opened = q.open(s.index);
      expect(opened.surah.index, s.index);
      expect(opened.ayahs.first.ayah, 1);
      expect(opened.ayahs.last.ayah, s.ayahs);
      expect(opened.ayahs.first.text.trim(), isNotEmpty,
          reason: 'surah ${s.index} opened on an empty first ayah');
      // consecutive numbering, no gaps and no repeats
      for (var i = 0; i < opened.ayahs.length; i++) {
        expect(opened.ayahs[i].ayah, i + 1);
      }
    }
  });

  test('the basmala is split the same way for every surah', () {
    final q = load();
    expect(q.basmala, isNotEmpty);

    // Al-Fatiha: the basmala *is* ayah 1, so it is not lifted out.
    final fatiha = q.open(1);
    expect(fatiha.basmala, isNull);
    expect(fatiha.ayahs.first.text, q.basmala);
    expect(fatiha.ayahs.length, 7);

    // Al-Baqara: glued on in the file, lifted out for the reader.
    final baqara = q.open(2);
    expect(baqara.basmala, q.basmala);
    expect(baqara.ayahs.first.text.startsWith(q.basmala), isFalse);
    expect(baqara.ayahs.first.text.trim(), 'الٓمٓ');
    expect(baqara.ayahs.length, 286);

    // At-Tawba: no basmala at all.
    final tawba = q.open(9);
    expect(tawba.basmala, isNull);
    expect(tawba.ayahs.first.text.startsWith(q.basmala), isFalse);

    // Every other surah: either the basmala was lifted out, or it never was
    // there. Nothing in between.
    for (final s in q.surahs) {
      if (s.index == 1 || s.index == 9) continue;
      final opened = q.open(s.index);
      expect(opened.basmala, q.basmala, reason: 'surah ${s.index} lost its basmala');
      expect(opened.ayahs.first.text.startsWith(q.basmala), isFalse,
          reason: 'surah ${s.index} still carries the basmala inside ayah 1');
      expect(opened.ayahs.first.text.trim(), isNotEmpty,
          reason: 'surah ${s.index} opened empty after the basmala was lifted');
    }
  });

  test('no ayah text is empty and nothing is longer than a page', () {
    final q = load();
    for (final s in q.surahs) {
      for (final a in q.open(s.index).ayahs) {
        expect(a.text.trim(), isNotEmpty, reason: 'empty ayah ${a.surah}:${a.ayah}');
        expect(a.text.length, lessThan(1400),
            reason: 'suspiciously long ayah ${a.surah}:${a.ayah}');
      }
    }
  });

  test('every daily ayah reference resolves to the same words', () {
    final q = load();
    final seen = <String>{};
    expect(dailyRefs, isNotEmpty);
    for (final ref in dailyRefs) {
      final ayah = q.at(ref.$1, ref.$2);
      expect(ayah.text.trim(), isNotEmpty, reason: 'empty ${ref.$1}:${ref.$2}');
      expect(ayah.surahName.trim(), isNotEmpty);
      expect(seen.add('${ref.$1}:${ref.$2}'), isTrue,
          reason: '${ref.$1}:${ref.$2} appears twice in the rotation');
    }
  });

  test('the daily card keeps to ayat that fit a quiet card', () {
    final q = load();
    for (final ref in dailyRefs) {
      final a = q.at(ref.$1, ref.$2);
      expect(a.text.length, lessThan(220),
          reason: '${ref.$1}:${ref.$2} is too long for the home card');
    }
  });
}
