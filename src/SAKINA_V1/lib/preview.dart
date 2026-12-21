// Screenshot harness. Not part of the app: `flutter build web -t lib/preview.dart`
// renders single states for stills. State comes from the URL query.
//
//   ?mode=adhkar&list=0&i=1&full=1&pal=green&taps=2
//   ?mode=dir&d=1
//
// Quran words are read from the bundled Tanzil file, never typed here.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/services.dart' show FontLoader;

import 'adhkar_page.dart' show AdhkarPage, appPalette;
import 'mushaf.dart' show MushafPage, MushafSearchPage;
import 'mushaf_pages.dart' show arDigits;
import 'mushaf_sheet.dart' show MushafPalette, MushafTheme;
import 'quran.dart';

Future<void> _loadFonts() async {
  // A custom entry does not get the app's fonts automatically on web; without
  // this every line draws with a fallback face and a yellow warning underline.
  for (final f in <List<String>>[
    <String>['Amiri', 'assets/fonts/Amiri-Regular.ttf'],
    <String>['AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf'],
  ]) {
    final l = FontLoader(f[0])..addFont(rootBundle.load(f[1]));
    await l.load();
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _loadFonts();
  final q = Uri.base.queryParameters;
  final mode = q['mode'] ?? 'adhkar';
  if (mode == 'dir') {
    runApp(_DirApp(dir: int.tryParse(q['d'] ?? '1') ?? 1));
  } else if (mode == 'index' || mode == 'search') {
    final theme = switch (q['pal']) {
      'cream' => MushafTheme.cream,
      'navy' => MushafTheme.navy,
      _ => MushafTheme.green,
    };
    appPalette.value = theme;
    final quran = QuranText.parse(
      await rootBundle.loadString('assets/quran/quran_uthmani.txt'),
      await rootBundle.loadString('assets/quran/quran-data.xml'),
    );
    runApp(
      _MushafApp(
        mode: mode,
        theme: theme,
        quran: quran,
        query: q['q'] ?? 'الرحمن',
      ),
    );
  } else {
    appPalette.value = switch (q['pal']) {
      'cream' => MushafTheme.cream,
      'navy' => MushafTheme.navy,
      _ => MushafTheme.green,
    };
    final list = int.tryParse(q['list'] ?? '0') ?? 0;
    final i = int.tryParse(q['i'] ?? '0') ?? 0;
    final taps = int.tryParse(q['taps'] ?? '0') ?? 0;
    runApp(
      _AdhkarApp(list: list, index: i, full: q['full'] == '1', taps: taps),
    );
  }
}

class _AdhkarApp extends StatelessWidget {
  final int list, index, taps;
  final bool full;
  const _AdhkarApp({
    required this.list,
    required this.index,
    required this.full,
    required this.taps,
  });

  @override
  Widget build(BuildContext context) {
    // The page reads its position from prefs, so the harness passes the counts
    // in directly and lets the page show them.
    final done = <String, int>{'${list == 0 ? 'm' : 'e'}_$index': taps};
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, fontFamily: 'Amiri'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        // A Material ancestor gives the page a DefaultTextStyle; without it
        // every line draws with the yellow underline of the fallback style.
        child: Material(
          color: Colors.transparent,
          child: AdhkarPage(
            done: done,
            onCount: (_, __, ___) {},
            onReset: () {},
            initialList: list,
            initialIndex: index,
            initialFull: full,
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ directions

class _DirApp extends StatelessWidget {
  final int dir;
  const _DirApp({required this.dir});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, fontFamily: 'Amiri'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: FutureBuilder<List<String>>(
          future: _ayahs(),
          builder: (context, snap) {
            final ayahs = snap.data ?? const <String>[];
            final d = dir == 2 ? _style2 : _style1;
            return Material(
              color: const Color(0xFFEFEFEA),
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 18, 28, 10),
                    child: Row(
                      children: <Widget>[
                        Text(
                          'الاتجاه ${arDigits(dir)}',
                          style: const TextStyle(
                            fontSize: 22,
                            color: Color(0xFF2B3A31),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Text(
                          d.blurb,
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.black.withOpacity(.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          _frame(_HomeMock(s: d, ayahs: ayahs)),
                          const SizedBox(width: 26),
                          _frame(_MushafMock(s: d, ayahs: ayahs)),
                          const SizedBox(width: 26),
                          _iconTile(d),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _frame(Widget child) => Container(
    width: 300,
    height: 666,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      boxShadow: <BoxShadow>[
        BoxShadow(
          color: Colors.black.withOpacity(.18),
          blurRadius: 18,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: FittedBox(
      fit: BoxFit.cover,
      child: SizedBox(width: 412, height: 915, child: child),
    ),
  );

  Widget _iconTile(_Style s) => Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Container(
        width: 210,
        height: 210,
        decoration: BoxDecoration(
          color: s.iconBg,
          borderRadius: BorderRadius.circular(46),
          border: s.iconBorder == null
              ? null
              : Border.all(color: s.iconBorder!, width: 1.4),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withOpacity(.16),
              blurRadius: 16,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          'تذكير',
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 108,
            height: 1.0,
            color: s.iconInk,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'الأيقونة',
        style: TextStyle(fontSize: 13, color: Colors.black.withOpacity(.45)),
      ),
    ],
  );
}

Future<List<String>> _ayahs() async {
  final raw = await rootBundle.loadString('assets/quran/quran_uthmani.txt');
  final out = <String>[];
  for (final line in raw.split('\n')) {
    if (line.startsWith('68|')) {
      final parts = line.split('|');
      if (parts.length >= 3) out.add(parts.sublist(2).join('|'));
      if (out.length >= 11) break;
    }
  }
  return out;
}

class _Style {
  final String blurb;
  final Color page,
      ink,
      muted,
      accent,
      card,
      cardBorder,
      tabBar,
      tabInk,
      iconBg,
      iconInk,
      mushafPaper,
      mushafInk,
      bannerBg,
      bannerInk,
      cardInk,
      cardAccent;
  final Color? iconBorder;
  final bool cardIsWhite;
  const _Style({
    required this.blurb,
    required this.page,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.card,
    required this.cardBorder,
    required this.tabBar,
    required this.tabInk,
    required this.iconBg,
    required this.iconInk,
    required this.mushafPaper,
    required this.mushafInk,
    required this.bannerBg,
    required this.bannerInk,
    required this.cardInk,
    required this.cardAccent,
    this.iconBorder,
    this.cardIsWhite = false,
  });
}

const _Style _style1 = _Style(
  blurb: 'ورق أبيض، الأخضر لمسة',
  page: Color(0xFFFFFFFF),
  ink: Color(0xFF14261C),
  muted: Color(0xFF7A8B81),
  accent: Color(0xFF17603E),
  card: Color(0xFFFFFFFF),
  cardBorder: Color(0xFFDCE8DF),
  tabBar: Color(0xFFFFFFFF),
  tabInk: Color(0xFF17603E),
  iconBg: Color(0xFFFFFFFF),
  iconInk: Color(0xFF17603E),
  iconBorder: Color(0xFFDCE8DF),
  mushafPaper: Color(0xFFFFFDF6),
  mushafInk: Color(0xFF1B3B2A),
  bannerBg: Color(0xFFFFFDF6),
  bannerInk: Color(0xFF17603E),
  cardInk: Color(0xFF14261C),
  cardAccent: Color(0xFF17603E),
);

const _Style _style2 = _Style(
  blurb: 'أخضر سطح، أبيض محتوى',
  page: Color(0xFF11432E),
  ink: Color(0xFFFFFFFF),
  muted: Color(0xB3FFFFFF),
  accent: Color(0xFFFFFFFF),
  card: Color(0xFFFFFFFF),
  cardBorder: Color(0x00000000),
  cardIsWhite: true,
  tabBar: Color(0xFF0D3625),
  tabInk: Color(0xFFFFFFFF),
  iconBg: Color(0xFF11432E),
  iconInk: Color(0xFFFFFFFF),
  mushafPaper: Color(0xFFFFFFFF),
  mushafInk: Color(0xFF14301F),
  bannerBg: Color(0xFF11432E),
  bannerInk: Color(0xFFFFFFFF),
  cardInk: Color(0xFF14261C),
  cardAccent: Color(0xFF17603E),
);

// --------------------------------------------------------------------- home

class _HomeMock extends StatelessWidget {
  final _Style s;
  final List<String> ayahs;
  const _HomeMock({required this.s, required this.ayahs});

  @override
  Widget build(BuildContext context) {
    final onGreen = s.page != const Color(0xFFFFFFFF);
    return Container(
      color: s.page,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Text(
                    'تذكير',
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 42,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: s.accent,
                    ),
                  ),
                  Text(
                    'الأحد ٢٠ ديسمبر',
                    style: TextStyle(fontSize: 13, color: s.muted),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'الصلاة الجاية',
                    style: TextStyle(fontSize: 14, color: s.muted),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        'العصر',
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 54,
                          height: 1.0,
                          fontWeight: FontWeight.w700,
                          color: onGreen ? s.ink : s.accent,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(
                          '٢:٣٧ م',
                          style: TextStyle(fontSize: 20, color: s.muted),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: 14,
                  horizontal: 10,
                ),
                decoration: BoxDecoration(
                  color: onGreen ? s.card : s.card,
                  borderRadius: BorderRadius.circular(16),
                  border: onGreen ? null : Border.all(color: s.cardBorder),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    for (final t in <List<String>>[
                      <String>['الفجر', '٥:١٤'],
                      <String>['الظهر', '١١:٥٣'],
                      <String>['العصر', '٢:٣٧'],
                      <String>['المغرب', '٤:٥٦'],
                      <String>['العشاء', '٦:٢٠'],
                    ])
                      Column(
                        children: <Widget>[
                          Text(
                            t[0],
                            style: TextStyle(
                              fontSize: 12,
                              color: s.cardInk.withOpacity(.55),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            t[1],
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: s.cardAccent,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'وردك النهاردة',
                    style: TextStyle(fontSize: 14, color: s.muted),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '٢١ صفحة — من صفحة ١ لـ ٢١',
                    style: TextStyle(
                      fontSize: 19,
                      color: onGreen ? s.ink : s.ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 17),
                decoration: BoxDecoration(
                  color: onGreen ? s.card : s.accent,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  'ابدأ الورد',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: onGreen ? s.cardAccent : Colors.white,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  color: s.card,
                  borderRadius: BorderRadius.circular(16),
                  border: onGreen ? null : Border.all(color: s.cardBorder),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      'آية اليوم',
                      style: TextStyle(
                        fontSize: 12,
                        color: s.cardInk.withOpacity(.5),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ayahs.isEmpty ? '' : ayahs[0],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'AmiriQuran',
                        fontSize: 23,
                        height: 1.9,
                        color: s.cardAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'الختمة · ٠ من ٦٠٤',
                    style: TextStyle(fontSize: 13, color: s.muted),
                  ),
                  Text(
                    '٤ أيام متواصلة',
                    style: TextStyle(fontSize: 13, color: s.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              height: 62,
              color: s.tabBar,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: <Widget>[
                  for (final t in <String>[
                    'المواقيت',
                    'المصحف',
                    'الأذكار',
                    'السبحة',
                    'الإعدادات',
                  ])
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.circle_outlined, size: 19, color: s.tabInk),
                        const SizedBox(height: 3),
                        Text(
                          t,
                          style: TextStyle(fontSize: 10, color: s.tabInk),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------- mushaf

class _MushafMock extends StatelessWidget {
  final _Style s;
  final List<String> ayahs;
  const _MushafMock({required this.s, required this.ayahs});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: s.mushafPaper,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            Container(
              margin: const EdgeInsets.fromLTRB(18, 14, 18, 0),
              padding: const EdgeInsets.symmetric(vertical: 9),
              decoration: BoxDecoration(
                color: s.bannerBg,
                borderRadius: BorderRadius.circular(8),
                border: s.bannerBg == s.mushafPaper
                    ? Border.all(color: s.bannerInk.withOpacity(.35))
                    : null,
              ),
              child: Text(
                'سورة القلم · الجزء ٢٩',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: s.bannerInk,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26),
              child: Text(
                ayahs.skip(1).join(' ﴿${arDigits(2)}﴾ '),
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: 25,
                  height: 2.0,
                  color: s.mushafInk,
                ),
              ),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: Text(
                '٥٢٨',
                style: TextStyle(
                  fontSize: 14,
                  color: s.mushafInk.withOpacity(.55),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- mushaf stills

class _MushafApp extends StatelessWidget {
  final String mode;
  final MushafTheme theme;
  final QuranText quran;
  final String query;
  const _MushafApp({
    required this.mode,
    required this.theme,
    required this.quran,
    required this.query,
  });

  @override
  Widget build(BuildContext context) {
    final pal = MushafPalette.of(theme);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, fontFamily: 'Amiri'),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: pal.paperTop,
          child: mode == 'search'
              ? MushafSearchPage(
                  quran: quran,
                  palette: pal,
                  initialQuery: query,
                )
              : MushafPage(quran: quran, initialTheme: theme),
        ),
      ),
    );
  }
}
