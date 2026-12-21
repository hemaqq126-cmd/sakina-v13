import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// The tafsir and the translation, kept in two files of their own and looked up
/// by `surah:ayah`.
///
/// The Quran text is never touched: the mushaf still reads the Tanzil file
/// word for word, and these are separate fields beside it.
///
/// Sources, both named in the app (see [tafsirCredit] and [translationCredit]):
///  * التفسير الميسر — issued by مجمع الملك فهد لطباعة المصحف الشريف, taken from
///    the `tafsir_api` collection (MIT licensed repository).
///  * English: Muhammad Marmaduke Pickthall, *The Meaning of the Glorious
///    Koran* (1930), public domain, text supplied through the `quran-api`
///    collection (Unlicense).
class Tafsir {
  static const String tafsirCredit =
      'التفسير الميسر — إصدار مجمع الملك فهد لطباعة المصحف الشريف';
  static const String tafsirLink = 'https://qurancomplex.gov.sa';
  static const String translationCredit =
      'English: Muhammad Marmaduke Pickthall, The Meaning of the Glorious '
      'Koran (1930) — public domain';
  static const String translationLink =
      'https://tanzil.net/trans/';

  Map<String, String>? _ar;
  Map<String, String>? _en;

  bool get ready => _ar != null && _en != null;

  static String key(int surah, int ayah) => '$surah:$ayah';

  /// Loads both files once, on the first time a sheet asks for them, so the app
  /// starts as fast as it did before they existed.
  Future<void> load() async {
    if (_ar != null && _en != null) return;
    final rawAr = await rootBundle.loadString('assets/quran/tafsir_ar.json');
    final rawEn = await rootBundle.loadString('assets/quran/translation_en.json');
    _ar ??= (jsonDecode(rawAr) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as String));
    _en ??= (jsonDecode(rawEn) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v as String));
  }

  String? arabic(int surah, int ayah) => _ar?[key(surah, ayah)];
  String? english(int surah, int ayah) => _en?[key(surah, ayah)];

  /// For tests: hand the maps in directly instead of reading the bundle.
  void useForTest({Map<String, String>? arabic, Map<String, String>? english}) {
    _ar = arabic;
    _en = english;
  }

  /// How many ayat the loaded tafsir actually answers for.
  int get arabicCount => _ar?.length ?? 0;
  int get englishCount => _en?.length ?? 0;
}
