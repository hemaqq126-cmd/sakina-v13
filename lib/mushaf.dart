import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio.dart';
import 'ayat_data.dart';
import 'bookmarks.dart';
import 'main.dart' show gold, ivory, muted;
import 'mushaf_pages.dart';
import 'mushaf_sheet.dart';
import 'pagination.dart';
import 'quran.dart';
import 'quran_search.dart';
import 'storage.dart';
import 'tafsir.dart';
import 'share.dart';

/// The mushaf section. Two ways to read the same bundled text:
///
///  * ورقي — the printed page: 604 pages from Tanzil's page table, one page per
///    screen, turned by swiping (a swipe to the right goes forward, the way an
///    Arabic book opens), with the frame, the surah banner, the basmala, the
///    ayah medallions and the page number.
///  * متصل — the continuous reading this app already had, a surah at a time.
///
/// Nothing here types a letter of the Quran: every word comes from
/// [QuranText], which reads the bundled Tanzil files.
class MushafPage extends StatefulWidget {
  final QuranText? quran;

  /// Set to a page number to jump the reader there (the home card does this
  /// when he taps today's portion). The reader clears it after jumping.
  final ValueNotifier<int?>? jumpPage;

  /// Called with each page he lands on, so the khatma card can follow him.
  final void Function(int page)? onPageSeen;

  /// Only the screenshot harness passes this; the app leaves it null and the
  /// page restores the palette he chose from the saved prefs.
  final MushafTheme? initialTheme;

  const MushafPage({
    super.key,
    required this.quran,
    this.jumpPage,
    this.onPageSeen,
    this.initialTheme,
  });

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  bool _ready = false;
  bool _pageMode = true;
  MushafTheme _theme = MushafTheme.green;
  int _page = 1;
  String? _selected;
  double _textScale = 1.0;
  int? _surah;
  bool _inReading = false;

  final AyahPlayer _player = AyahPlayer();
  final Tafsir _tafsir = Tafsir();
  bool _downloading = false;
  double _downloadProgress = 0;

  PageController? _pages;
  final ScrollController _scroll = ScrollController();
  double _restoreOffset = 0;
  bool _restored = false;

  bool _noticeOn = false;
  Timer? _noticeTimer;
  DateTime _lastNotice = DateTime.fromMillisecondsSinceEpoch(0);

  static const String _kMode = 'mushaf_mode';
  static const String _kPage = 'mushaf_page';
  static const String _kPalette = 'mushaf_palette';
  static const String _kNightLegacy = 'mushaf_night';
  static const String _kScale = 'mushaf_text_scale';

  @override
  void initState() {
    super.initState();
    widget.jumpPage?.addListener(_onJump);
    _load();
  }

  void _onJump() {
    final p = widget.jumpPage?.value;
    if (p == null) return;
    widget.jumpPage!.value = null;
    _goToPage(p);
  }

  void _goToPage(int page) {
    final target = page.clamp(1, mushafPageCount);
    setState(() {
      _inReading = true;
      _pageMode = true;
      _page = target;
    });
    _prefs((p) {
      p.setInt(_kPage, target);
      p.setString(_kMode, 'page');
    });
    final c = _pages;
    if (c != null && c.hasClients) {
      c.jumpToPage(_indexOfPage(target));
    } else {
      _pages?.dispose();
      setState(
        () => _pages = PageController(initialPage: _indexOfPage(target)),
      );
    }
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final mode = p.getString(_kMode);
    final page = p.getInt(_kPage) ?? 1;
    final paletteName = p.getString(_kPalette);
    final legacyNight = p.getBool(_kNightLegacy) ?? false;
    final surah = p.getInt('mushaf_surah');
    if (!mounted) return;
    setState(() {
      _pageMode = mode != 'scroll';
      _page = (page < 1 || page > mushafPageCount) ? 1 : page;
      _theme =
          widget.initialTheme ??
          (paletteName == null
              ? (legacyNight ? MushafTheme.navy : MushafTheme.green)
              : MushafPalette.themeOf(paletteName));
      _textScale = (p.getDouble(_kScale) ?? 1.0).clamp(0.85, 1.5);
      _surah = (surah == null || surah < 1 || surah > 114) ? null : surah;
      _restoreOffset = p.getDouble('mushaf_offset_${_surah ?? 1}') ?? 0;
      _pages = PageController(initialPage: _indexOfPage(_page));
      _ready = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyRestore());
  }

  void _applyRestore() {
    if (_restored || _restoreOffset <= 0 || !_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    _scroll.jumpTo(math.min(_restoreOffset, max));
    _restored = true;
  }

  Future<void> _prefs(void Function(SharedPreferences p) change) async {
    final p = await SharedPreferences.getInstance();
    change(p);
  }

  void _setMode(bool pageMode) {
    setState(() => _pageMode = pageMode);
    _prefs((p) => p.setString(_kMode, pageMode ? 'page' : 'scroll'));
  }

  /// Green, then the printed cream page, then the navy night page, and round
  /// again. The whole mushaf takes the palette: header, frame, medallions,
  /// banner, the ayah highlight and the player bar.
  void _cyclePalette() {
    final next = switch (_theme) {
      MushafTheme.green => MushafTheme.cream,
      MushafTheme.cream => MushafTheme.navy,
      MushafTheme.navy => MushafTheme.green,
    };
    setState(() => _theme = next);
    _prefs((p) {
      p.setString(_kPalette, MushafPalette.nameOf(next));
      p.setBool(_kNightLegacy, next == MushafTheme.navy);
    });
  }

  /// The PageView runs reversed so that a swipe to the right turns forward,
  /// the way he asked for. With `reverse: true` the index runs opposite to the
  /// page number, hence these two.
  static int _indexOfPage(int page) => mushafPageCount - page;
  static int _pageOfIndex(int index) => mushafPageCount - index;

  void _rememberPage(int page) {
    setState(() => _page = page);
    _prefs((p) => p.setInt(_kPage, page));
    widget.onPageSeen?.call(page);
  }

  Future<void> _rememberScroll(int surah, double offset) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('mushaf_surah', surah);
    await p.setDouble('mushaf_offset_$surah', offset);
  }

  /// Opens the page an ayah is printed on (used by the index, the search and
  /// the bookmarks).
  void _openAt(int sura, int aya) {
    final page = pageOfAyah(sura, aya);
    setState(() {
      _inReading = true;
      _pageMode = true;
      _page = page;
    });
    _prefs((p) {
      p.setInt(_kPage, page);
      p.setString(_kMode, 'page');
    });
    final c = _pages;
    if (c != null && c.hasClients) {
      c.jumpToPage(_indexOfPage(page));
    } else {
      _pages?.dispose();
      setState(() => _pages = PageController(initialPage: _indexOfPage(page)));
    }
  }

  void _openSurahContinuous(int surah) {
    setState(() {
      _surah = surah;
      _restoreOffset = 0;
      _restored = false;
      _inReading = true;
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => _restoreOffset = p.getDouble('mushaf_offset_$surah') ?? 0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyRestore());
    });
  }

  void _onFastFling() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final now = DateTime.now();
      if (now.difference(_lastNotice) < const Duration(seconds: 6)) return;
      _lastNotice = now;
      setState(() => _noticeOn = true);
      _noticeTimer?.cancel();
      _noticeTimer = Timer(const Duration(milliseconds: 2600), () {
        if (mounted) setState(() => _noticeOn = false);
      });
    });
  }

  @override
  void dispose() {
    widget.jumpPage?.removeListener(_onJump);
    _noticeTimer?.cancel();
    if (_surah != null && _scroll.hasClients) {
      _rememberScroll(_surah!, _scroll.offset);
    }
    _scroll.dispose();
    _pages?.dispose();
    _player.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------------ shell

  @override
  Widget build(BuildContext context) {
    final q = widget.quran;
    final pal = MushafPalette.of(_theme);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[pal.paperTop, pal.paperBottom],
        ),
      ),
      child: SafeArea(
        child: q == null || !_ready
            ? const Center(child: CircularProgressIndicator(color: gold))
            : Column(
                children: <Widget>[
                  _header(q, pal),
                  _modeSwitch(pal),
                  Expanded(child: _body(q, pal)),
                ],
              ),
      ),
    );
  }

  Widget _header(QuranText q, MushafPalette pal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 0),
      child: Row(
        children: <Widget>[
          if (_inReading)
            IconButton(
              onPressed: () {
                if (!_pageMode && _surah != null && _scroll.hasClients) {
                  _rememberScroll(_surah!, _scroll.offset);
                }
                setState(() => _inReading = false);
              },
              icon: Icon(
                Icons.arrow_forward_rounded,
                color: pal.gold,
                size: 20,
              ),
              tooltip: 'رجوع',
            ),
          Expanded(
            child: Text(
              _pageMode && _inReading
                  ? 'الجزء ${arDigits(juzOfPage(_page))}'
                  : (_inReading && _surah != null
                        // the same rule as the page mode: the juz' he is in
                        ? 'الجزء ${arDigits(juzOfPage(pageOfAyah(_surah!, 1)))}'
                        : 'المصحف'),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: pal.ink,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'بحث',
            onPressed: () async {
              final hit = await Navigator.of(context).push<(int, int)>(
                MaterialPageRoute<(int, int)>(
                  builder: (_) => MushafSearchPage(quran: q, palette: pal),
                ),
              );
              if (hit != null) _openAt(hit.$1, hit.$2);
            },
            icon: Icon(Icons.search_rounded, color: pal.gold, size: 20),
          ),
          IconButton(
            tooltip: 'العلامات',
            onPressed: () => _bookmarksSheet(q),
            icon: Icon(
              Icons.bookmark_border_rounded,
              color: pal.gold,
              size: 20,
            ),
          ),
          IconButton(
            tooltip: 'ألوان الصفحة',
            onPressed: _cyclePalette,
            icon: Icon(
              switch (_theme) {
                MushafTheme.green => Icons.dark_mode_outlined,
                MushafTheme.cream => Icons.palette_outlined,
                MushafTheme.navy => Icons.light_mode_rounded,
              },
              color: pal.gold,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _modeSwitch(MushafPalette pal) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Row(
        children: <Widget>[
          _sizeButton(Icons.remove, 'تصغير الخط', pal, () {
            _setScale(_textScale - 0.08);
          }),
          const SizedBox(width: 4),
          _sizeButton(Icons.add, 'تكبير الخط', pal, () {
            _setScale(_textScale + 0.08);
          }),
          const Spacer(),
          _modePill('ورقي', _pageMode, pal, () => _setMode(true)),
          const SizedBox(width: 8),
          _modePill('متصل', !_pageMode, pal, () => _setMode(false)),
          const Spacer(),
          const SizedBox(width: 76),
        ],
      ),
    );
  }

  Widget _sizeButton(
    IconData icon,
    String tooltip,
    MushafPalette pal,
    VoidCallback onTap,
  ) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      icon: Icon(icon, size: 17, color: pal.gold),
      style: IconButton.styleFrom(
        minimumSize: const Size(34, 34),
        side: BorderSide(color: pal.gold.withOpacity(.35)),
        shape: const CircleBorder(),
      ),
    );
  }

  Widget _modePill(
    String label,
    bool on,
    MushafPalette pal,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
        decoration: BoxDecoration(
          color: on ? pal.gold.withOpacity(.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: on ? pal.gold.withOpacity(.75) : pal.gold.withOpacity(.3),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'Amiri',
            fontSize: 15,
            height: 1.2,
            color: on ? pal.gold : pal.ink.withOpacity(.55),
          ),
        ),
      ),
    );
  }

  Widget _body(QuranText q, MushafPalette pal) {
    final Widget content;
    if (!_inReading) {
      content = _index(q, pal);
    } else if (_pageMode) {
      content = _pageView(q, pal);
    } else {
      content = _reader(q, _surah ?? 1);
    }
    return Column(
      children: <Widget>[
        Expanded(child: content),
        _playerBar(pal),
      ],
    );
  }

  // --------------------------------------------------------------- listening
  Widget _playerBar(MushafPalette pal) {
    return AnimatedBuilder(
      animation: _player,
      builder: (context, _) {
        if (_player.ref == null && !_downloading)
          return const SizedBox.shrink();
        final label = _player.ayah != null
            ? 'سورة ${_player.surah} · آية ${_player.ayah}'
            : (_player.surah != null ? 'سورة ${_player.surah}' : 'التلاوة');
        return Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: pal.paperBottom,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: pal.gold.withOpacity(.35)),
          ),
          child: Row(
            children: <Widget>[
              IconButton(
                onPressed: _player.loading
                    ? null
                    : () {
                        if (_player.playing) {
                          _player.pause();
                        } else if (_player.ayah != null &&
                            _player.surah != null) {
                          _player.play(_player.surah!, _player.ayah!);
                        } else {
                          _player.resume();
                        }
                      },
                icon: Icon(
                  _player.loading
                      ? Icons.hourglass_top_rounded
                      : (_player.playing
                            ? Icons.pause_circle_filled_rounded
                            : Icons.play_circle_fill_rounded),
                  color: pal.gold,
                  size: 30,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        color: pal.ink,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                    Text(
                      _downloading
                          ? 'بنزّل السورة… ${(_downloadProgress * 100).round()}%'
                          : (_player.error ??
                                (_player.loading
                                    ? 'بيحمّل…'
                                    : (_player.playing ? 'بيتلو' : 'موقوف'))),
                      style: TextStyle(
                        color: _player.error != null
                            ? const Color(0xFFE0A37A)
                            : pal.ink.withOpacity(.6),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              if (_downloading)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: gold.withOpacity(.8),
                    ),
                  ),
                ),
              IconButton(
                onPressed: () => _player.stop(),
                icon: Icon(
                  Icons.close_rounded,
                  color: pal.ink.withOpacity(.55),
                  size: 18,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// One tap: select the ayah and start it. Tapping the one already playing
  /// pauses it; tapping another switches to it.
  Future<void> _onAyahTap(Ayah a) async {
    final ref = '${a.surah}:${a.ayah}';
    if (_selected == ref && _player.playing) {
      await _player.pause();
      if (mounted) setState(() {});
      return;
    }
    setState(() => _selected = ref);
    await _player.play(a.surah, a.ayah);
    if (!mounted) return;
    final err = _player.error;
    if (err != null) _toast('$err — نزّل السورة واسمعها من الموبايل');
  }

  void _setScale(double v) {
    setState(() => _textScale = v.clamp(0.85, 1.5));
    _prefs((p) => p.setDouble(_kScale, _textScale));
  }

  Future<void> _listen(Ayah a) async {
    await _player.play(a.surah, a.ayah);
    if (!mounted) return;
    final err = _player.error;
    if (err != null) _toast('$err — نزّل السورة واسمعها من الموبايل');
  }

  Future<void> _downloadSurah(Ayah a) async {
    if (!canKeepFiles) {
      // In the browser there is no file store to promise, so the surah streams
      // from the same address the app would have downloaded.
      await _player.playSource(Recitation.surahUrl(a.surah),
          surahNumber: a.surah);
      if (!mounted) return;
      final err = _player.error;
      if (err != null) _toast('$err — جرّب تاني لما يكون النت أحسن');
      return;
    }
    setState(() {
      _downloading = true;
      _downloadProgress = 0;
    });
    try {
      final src = await SurahDownloads.download(
        a.surah,
        onProgress: (r, t) {
          if (t > 0 && mounted) {
            setState(() => _downloadProgress = r / t);
          }
        },
      );
      if (!mounted) return;
      setState(() => _downloading = false);
      _toast('سورة ${a.surahName} اتحمّلت. هتشتغل من غير نت.');
      await _player.playSource(src, surahNumber: a.surah);
    } catch (_) {
      if (!mounted) return;
      setState(() => _downloading = false);
      _toast('التنزيل ما كمّلش. جرّب تاني لما يكون النت أحسن.');
    }
  }

  Future<void> _openTafsir(Ayah a) async {
    await _tafsir.load();
    if (!mounted) return;
    final text = _tafsir.arabic(a.surah, a.ayah);
    await _textSheet(
      title: 'التفسير · ${a.reference}',
      body: text ?? 'التفسير مش متاح للآية دي.',
      arabic: true,
      footer: Tafsir.tafsirCredit,
    );
  }

  Future<void> _openTranslation(Ayah a) async {
    await _tafsir.load();
    if (!mounted) return;
    final text = _tafsir.english(a.surah, a.ayah);
    await _textSheet(
      title: 'Translation · ${a.surahName} ${a.ayah}',
      body: text ?? 'No translation for this ayah.',
      arabic: false,
      footer: Tafsir.translationCredit,
    );
  }

  Future<void> _textSheet({
    required String title,
    required String body,
    required bool arabic,
    required String footer,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0D211A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) {
        final h = MediaQuery.of(sheet).size.height;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: h * .82),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          textAlign: arabic ? TextAlign.right : TextAlign.left,
                          textDirection: arabic
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'Amiri',
                            color: gold,
                            fontSize: 15,
                            height: 1.5,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheet).pop(),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: muted,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: gold.withOpacity(.14)),
                Flexible(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                    children: <Widget>[
                      SelectableText(
                        body,
                        textAlign: arabic ? TextAlign.right : TextAlign.left,
                        textDirection: arabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          fontFamily: arabic ? 'Amiri' : null,
                          color: ivory,
                          fontSize: arabic ? 17 : 15,
                          height: arabic ? 2.0 : 1.7,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        footer,
                        textAlign: arabic ? TextAlign.right : TextAlign.left,
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ index
  Widget _index(QuranText q, MushafPalette pal) {
    // The list sits on the mushaf's own paper, so it has to be written in the
    // paper's ink. It used to use the app frame's ivory and muted, which are
    // cream on cream on the cream page: the surah names all but vanished.
    final nameInk = pal.ink;
    final subInk = Color.alphaBlend(pal.ink.withOpacity(.62), pal.paperTop);
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '١١٤ سورة',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: subInk, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: q.surahs.length,
            separatorBuilder: (_, __) =>
                Divider(height: 1, color: pal.gold.withOpacity(.14)),
            itemBuilder: (c, i) {
              final s = q.surahs[i];
              return ListTile(
                onTap: () => _pageMode
                    ? _openAt(s.index, 1)
                    : _openSurahContinuous(s.index),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                leading: _Medallion('${s.index}', size: 34),
                title: Text(
                  s.name,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontFamily: 'Amiri',
                    color: nameInk,
                    fontSize: 21,
                    height: 1.4,
                  ),
                ),
                subtitle: Text(
                  '${s.origin} · ${arDigits(s.ayahs)} آية · ص ${arDigits(pageOfAyah(s.index, 1))}',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: subInk, fontSize: 11),
                ),
                trailing: Icon(Icons.chevron_left, color: pal.gold, size: 18),
              );
            },
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------------- page
  Widget _pageView(QuranText q, MushafPalette pal) {
    final c = _pages;
    if (c == null) return const SizedBox.shrink();
    return PageView.builder(
      controller: c,
      reverse: true,
      itemCount: mushafPageCount,
      onPageChanged: (i) => _rememberPage(_pageOfIndex(i)),
      itemBuilder: (context, i) => MushafSheet(
        quran: q,
        page: _pageOfIndex(i),
        palette: pal,
        selected: _selected,
        scale: _textScale,
        onAyahTap: _onAyahTap,
        onAyahLongPress: _ayahMenu,
      ),
    );
  }

  // ------------------------------------------------------------- continuous
  Widget _reader(QuranText q, int surah) {
    final opened = q.open(surah);
    return Stack(
      children: <Widget>[
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is ScrollEndNotification) {
              _rememberScroll(surah, n.metrics.pixels);
            }
            return false;
          },
          child: ListView(
            controller: _scroll,
            physics: ReverentScrollPhysics(onFastFling: _onFastFling),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: <Widget>[
              Column(
                children: <Widget>[
                  Text(
                    'سورة ${opened.surah.name}',
                    style: const TextStyle(
                      fontFamily: 'Amiri',
                      color: ivory,
                      fontSize: 22,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${opened.surah.origin} · ${opened.surah.ayahs} آية',
                    style: const TextStyle(color: muted, fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  Container(height: 1, color: gold.withOpacity(.18)),
                  if (opened.basmala != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Text(
                      opened.basmala!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: 'AmiriQuran',
                        color: ivory,
                        fontSize: 20,
                        height: 1.9,
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
              RichText(
                textAlign: TextAlign.justify,
                textDirection: TextDirection.rtl,
                text: TextSpan(
                  style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    color: ivory,
                    fontSize: 22,
                    height: 2.05,
                  ),
                  children: <InlineSpan>[
                    for (final a in opened.ayahs) ...<InlineSpan>[
                      TextSpan(text: '${a.text} '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _Medallion('${a.ayah}', size: 22),
                        ),
                      ),
                      const TextSpan(text: ' '),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 16,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 320),
              opacity: _noticeOn ? 1 : 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D211A).withOpacity(.92),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: gold.withOpacity(.28)),
                  ),
                  child: const Text(
                    'تمهّل، هذا كلام الله',
                    style: TextStyle(
                      color: gold,
                      fontSize: 13,
                      fontFamily: 'Amiri',
                      height: 1.4,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------- ayah long press
  Future<void> _ayahMenu(Ayah a) async {
    final marks = await Bookmarks.load();
    final saved = marks.contains(Bookmarks.ref(a.surah, a.ayah));
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0D211A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  a.text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(
                    fontFamily: 'AmiriQuran',
                    color: ivory,
                    fontSize: 17,
                    height: 1.9,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  a.reference,
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: gold, fontSize: 12),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: gold.withOpacity(.14)),
                const SizedBox(height: 8),
                _sheetAction(
                  icon: Icons.menu_book_rounded,
                  label: 'التفسير',
                  onTap: () {
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    _openTafsir(a);
                  },
                ),
                _sheetAction(
                  icon: Icons.translate_rounded,
                  label: 'الترجمة',
                  onTap: () {
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    _openTranslation(a);
                  },
                ),
                _sheetAction(
                  icon: Icons.play_circle_outline_rounded,
                  label: 'الاستماع · ${Recitation.reciterName}',
                  onTap: () {
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    _listen(a);
                  },
                ),
                _sheetAction(
                  icon: Icons.download_rounded,
                  label: 'تنزيل السورة للاستماع بدون نت',
                  onTap: () {
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    _downloadSurah(a);
                  },
                ),
                Divider(height: 1, color: gold.withOpacity(.14)),
                const SizedBox(height: 8),
                _sheetAction(
                  icon: Icons.copy_rounded,
                  label: 'نسخ الآية',
                  onTap: () async {
                    await Clipboard.setData(
                      ClipboardData(text: '${a.text}\n${a.reference}'),
                    );
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    if (mounted) _toast('تم النسخ');
                  },
                ),
                _sheetAction(
                  icon: Icons.ios_share_rounded,
                  label: 'مشاركة',
                  onTap: () async {
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    await shareAyah(a);
                  },
                ),
                _sheetAction(
                  icon: saved
                      ? Icons.bookmark_remove_rounded
                      : Icons.bookmark_add_outlined,
                  label: saved ? 'إزالة العلامة' : 'حفظ علامة',
                  onTap: () async {
                    await Bookmarks.toggle(a.surah, a.ayah);
                    if (sheet.mounted) Navigator.of(sheet).pop();
                    if (mounted)
                      _toast(saved ? 'اتشالت العلامة' : 'اتحفظت علامة');
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _sheetAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(icon, color: gold, size: 20),
      title: Text(
        label,
        textAlign: TextAlign.right,
        style: const TextStyle(color: ivory, fontSize: 15),
      ),
    );
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF17352B),
        duration: const Duration(milliseconds: 1600),
        content: Text(
          text,
          textAlign: TextAlign.right,
          style: const TextStyle(color: Color(0xFFF3EEDF)),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ bookmarks
  Future<void> _bookmarksSheet(QuranText q) async {
    final marks = await Bookmarks.load();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0D211A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheet) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'العلامات',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: ivory,
                    fontSize: 18,
                    fontFamily: 'Amiri',
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 8),
                if (marks.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      'مفيش علامات لسه. اضغط مطوّل على أي آية وحطّ عليها علامة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 13, height: 1.6),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 380),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: marks.length,
                      separatorBuilder: (_, __) =>
                          Divider(height: 1, color: gold.withOpacity(.1)),
                      itemBuilder: (c, i) {
                        final ref = Bookmarks.parse(marks[i]);
                        if (ref == null) return const SizedBox.shrink();
                        final a = q.at(ref.$1, ref.$2);
                        return ListTile(
                          onTap: () {
                            Navigator.of(sheet).pop();
                            _openAt(a.surah, a.ayah);
                          },
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 2,
                          ),
                          title: Text(
                            a.text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              fontFamily: 'AmiriQuran',
                              color: ivory,
                              fontSize: 15,
                              height: 1.8,
                            ),
                          ),
                          subtitle: Text(
                            a.reference,
                            textAlign: TextAlign.right,
                            style: const TextStyle(color: gold, fontSize: 11),
                          ),
                          leading: IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: muted,
                              size: 16,
                            ),
                            onPressed: () async {
                              await Bookmarks.remove(marks[i]);
                              if (sheet.mounted) Navigator.of(sheet).pop();
                              if (mounted) _bookmarksSheet(q);
                            },
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Offline search over all 6236 ayat. Returns (sura, aya) to the caller.
class MushafSearchPage extends StatefulWidget {
  final QuranText quran;
  final MushafPalette palette;

  /// Only the screenshot harness passes this; the app leaves it null and the
  /// field starts empty.
  final String? initialQuery;
  const MushafSearchPage({
    super.key,
    required this.quran,
    required this.palette,
    this.initialQuery,
  });

  @override
  State<MushafSearchPage> createState() => _MushafSearchPageState();
}

class _MushafSearchPageState extends State<MushafSearchPage> {
  final TextEditingController _c = TextEditingController();
  final QuranSearchIndex _index = QuranSearchIndex();
  List<SearchHit> _hits = const <SearchHit>[];
  bool _typed = false;

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuery;
    if (q != null && q.trim().isNotEmpty) {
      _c.text = q;
      _typed = true;
      _hits = _index.search(widget.quran, q);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _run(String q) {
    setState(() {
      _typed = q.trim().length > 0;
      _hits = _index.search(widget.quran, q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pal = widget.palette;
    // This page is pushed as a bare route, so nothing above it supplies a
    // Material. A TextField and a ListTile both require one: without it every
    // row threw while building and the release APK painted its error box, the
    // flat grey sheet he sent. The Material is transparent, so the paper
    // gradient below is still what shows.
    return Material(
      color: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[pal.paperTop, pal.paperBottom],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(
                        Icons.arrow_forward_rounded,
                        color: pal.gold,
                        size: 20,
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _c,
                        autofocus: true,
                        onChanged: _run,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: pal.ink,
                          fontFamily: 'Amiri',
                          fontSize: 18,
                        ),
                        decoration: InputDecoration(
                          hintText: 'ابحث في القرآن',
                          hintStyle: TextStyle(
                            color: pal.ink.withOpacity(.55),
                            fontFamily: 'Amiri',
                            fontSize: 16,
                          ),
                          filled: true,
                          fillColor: Colors.white.withOpacity(.04),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(
                              color: gold.withOpacity(.25),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(
                              color: gold.withOpacity(.25),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(999),
                            borderSide: BorderSide(color: gold.withOpacity(.6)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (_typed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: <Widget>[
                      Text(
                        _hits.isEmpty
                            ? 'مفيش نتيجة'
                            : '${arDigits(_hits.length)} نتيجة',
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _hits.isEmpty
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'اكتب كلمة أو أكتر من غير تشكيل.\nمثال: الرحمن، الصبر، يسر',
                            textAlign: TextAlign.center,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: muted,
                              fontSize: 13,
                              height: 1.8,
                            ),
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                        itemCount: _hits.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: gold.withOpacity(.08)),
                        itemBuilder: (c, i) {
                          final h = _hits[i];
                          return ListTile(
                            onTap: () =>
                                Navigator.of(context)
                                    .pop((h.ayah.surah, h.ayah.ayah)),
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 4,
                            ),
                            title: Text(
                              h.ayah.text,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                fontFamily: 'AmiriQuran',
                                color: pal.ink,
                                fontSize: 17,
                                height: 1.9,
                              ),
                            ),
                            subtitle: Text(
                              '${h.ayah.reference} · صفحة ${arDigits(h.page)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(color: pal.gold, fontSize: 11),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scroll physics that eases off a hard flick. It never blocks the scroll — it
/// only takes the speed out of it — and it leaves ordinary reading untouched.
class ReverentScrollPhysics extends ClampingScrollPhysics {
  final VoidCallback onFastFling;
  const ReverentScrollPhysics({super.parent, required this.onFastFling});

  static const double threshold = 2600;

  @override
  ReverentScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      ReverentScrollPhysics(
        parent: buildParent(ancestor),
        onFastFling: onFastFling,
      );

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (velocity.abs() > threshold) {
      onFastFling();
      return super.createBallisticSimulation(position, velocity * 0.38);
    }
    return super.createBallisticSimulation(position, velocity);
  }
}

class _Medallion extends StatelessWidget {
  final String label;
  final double size;
  const _Medallion(this.label, {this.size = 26});

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFF12291F),
      border: Border.all(color: gold.withOpacity(.45)),
    ),
    child: Text(
      label,
      style: TextStyle(
        color: gold,
        fontSize: size * 0.40,
        fontFamily: 'Amiri',
        height: 1.0,
      ),
    ),
  );
}
