#!/usr/bin/env python3
"""Regenerate lib/mushaf_pages.dart from the bundled Tanzil quran-data.xml."""
import re
xml = open('assets/quran/quran-data.xml', encoding='utf-8').read()
pages = re.findall(r'<page index="(\d+)" sura="(\d+)" aya="(\d+)"\s*/>', xml)
assert len(pages) == 604, len(pages)
rows = [(int(s), int(a)) for _, s, a in pages]
out = ['// GENERATED FILE - do not edit by hand.',
       '// Regenerate with: python3 tool/gen_pages.py', '//',
       '// Source: the Tanzil Project `quran-data.xml`, <pages> section',
       '// (https://tanzil.net). Each entry is the FIRST ayah printed on that',
       '// page of the 604-page Madani mushaf; the last ayah of a page is the one',
       '// before the next page starts. No boundary here was chosen by hand.', '',
       'class PageStart {', '  final int sura;', '  final int aya;',
       '  const PageStart(this.sura, this.aya);', '}', '',
       'const int mushafPageCount = 604;', '',
       '/// Index 0 is page 1.',
       'const List<PageStart> mushafPageStarts = <PageStart>[']
for i in range(0, 604, 6):
    out.append('  ' + ', '.join('PageStart(%d, %d)' % r for r in rows[i:i + 6]) + ',')
juz = re.findall(r'<juz index="(\d+)" sura="(\d+)" aya="(\d+)"\s*/>', xml)
assert len(juz) == 30, len(juz)
out += ['];', '',
        '/// The first ayah of each of the 30 juz, from the same Tanzil file.',
        'const List<PageStart> mushafJuzStarts = <PageStart>[']
for i in range(0, 30, 6):
    out.append('  ' + ', '.join('PageStart(%s, %s)' % (r[1], r[2]) for r in juz[i:i + 6]) + ',')
out += ['];', '', "const String _arDigits = '٠١٢٣٤٥٦٧٨٩';", '',
        '/// Arabic-Indic digits, the way a mushaf prints its numbers.',
        'String arDigits(Object n) {', '  final s = n.toString();',
        '  final b = StringBuffer();', "  for (final ch in s.split('')) {",
        '    final d = int.tryParse(ch);',
        '    b.write(d == null ? ch : _arDigits[d]);', '  }', '  return b.toString();', '}']
open('lib/mushaf_pages.dart', 'w', encoding='utf-8').write('\n'.join(out) + '\n')
print('wrote lib/mushaf_pages.dart')
