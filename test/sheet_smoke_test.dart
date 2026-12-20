import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/mushaf_sheet.dart';
import 'package:sakina/quran.dart';

/// A printed page must build without throwing for every kind of page: the
/// opening page, a page that starts a surah, a dense page in Al-Baqarah, and
/// the last page of the book.
void main() {
  final quran = QuranText.parse(
    File('assets/quran/quran_uthmani.txt').readAsStringSync(),
    File('assets/quran/quran-data.xml').readAsStringSync(),
  );

  for (final page in <int>[1, 2, 3, 4, 47, 100, 552, 604]) {
    testWidgets('page $page lays out inside a phone screen', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Center(
            child: SizedBox(
              width: 380,
              height: 700,
              child: MushafSheet(
                quran: quran,
                page: page,
                palette: MushafPalette.green,
                onAyahTap: (_) {},
                onAyahLongPress: (_) {},
              ),
            ),
          ),
        ),
      ));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
