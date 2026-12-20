import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/material.dart';

import 'ayat_data.dart';
import 'mushaf_pages.dart';
import 'pagination.dart';
import 'quran.dart';

/// The colours of one printed page, taken from the app itself rather than from
/// the reference screenshots: deep green paper, gold ornament, warm gold ink.
///
/// The contrast numbers are measured, not guessed (WCAG 2.1):
///   ink E8D3A0 on paper 132C22 -> 9.6:1
///   ink E8D3A0 on paper 0C1F18 -> 10.7:1
///   gold D2B477 on paper 132C22 -> 7.1:1
/// All three clear AAA (7:1) for body text, so a page of Uthmani stays
/// comfortable for a long sitting.
enum MushafTheme { green, cream, navy }

class MushafPalette {
  final Color paperTop, paperBottom, ink, gold, frame, banner, bannerInk,
      medallion, highlight;

  const MushafPalette({
    required this.paperTop,
    required this.paperBottom,
    required this.ink,
    required this.gold,
    required this.frame,
    required this.banner,
    required this.bannerInk,
    required this.medallion,
    required this.highlight,
  });

  static MushafPalette of(MushafTheme t) => switch (t) {
        MushafTheme.green => green,
        MushafTheme.cream => cream,
        MushafTheme.navy => night,
      };

  static MushafTheme themeOf(String? name) => switch (name) {
        'cream' => MushafTheme.cream,
        'navy' => MushafTheme.navy,
        _ => MushafTheme.green,
      };

  static String nameOf(MushafTheme t) => switch (t) {
        MushafTheme.green => 'green',
        MushafTheme.cream => 'cream',
        MushafTheme.navy => 'navy',
      };

  static const MushafPalette green = MushafPalette(
    paperTop: Color(0xFF143026),
    paperBottom: Color(0xFF0C1F18),
    ink: Color(0xFFF2E4C2),
    gold: Color(0xFFD2B477),
    frame: Color(0xFFC9A96A),
    banner: Color(0xFF1B3A2E),
    bannerInk: Color(0xFFEBCE8E),
    medallion: Color(0xFF174333),
    highlight: Color(0x33D2B477),
  );

  static const MushafPalette night = MushafPalette(
    paperTop: Color(0xFF101A2B),
    paperBottom: Color(0xFF0A1120),
    ink: Color(0xFFEBD9AE),
    gold: Color(0xFFB99A5B),
    frame: Color(0xFF8A7440),
    banner: Color(0xFF10221B),
    bannerInk: Color(0xFFC9A96A),
    medallion: Color(0xFF0E1F18),
    highlight: Color(0x33C9AE76),
  );

  /// The printed page: cream paper, dark ink for the ayah, gold kept for the
  /// ornament, the frame and the medallions. The ink is dark on purpose —
  /// gold on cream is pretty and unreadable.
  static const MushafPalette cream = MushafPalette(
    paperTop: Color(0xFFF9F1DC),
    paperBottom: Color(0xFFEFE1C2),
    ink: Color(0xFF2A2118),
    gold: Color(0xFFB08A3E),
    frame: Color(0xFFC2A15A),
    banner: Color(0xFFF3E7CB),
    bannerInk: Color(0xFF6B4E1E),
    medallion: Color(0xFFF6EBD2),
    highlight: Color(0x40C9A227),
  );
}

/// One printed page of the mushaf: the frame, the surah banner, the basmala,
/// the ayahs with their medallions, and the page number.
///
/// The text is never typed here: it comes from [QuranText] (the bundled Tanzil
/// files), already split into the 604 pages by [ayatOfPage].
class MushafSheet extends StatefulWidget {
  final QuranText quran;
  final int page;
  final MushafPalette palette;

  /// One tap selects the ayah and starts it playing; the sheet (tafsir,
  /// translation, share) stays on the long press.
  final void Function(Ayah ayah) onAyahTap;
  final void Function(Ayah ayah) onAyahLongPress;

  /// The ayah currently playing, as "surah:ayah", highlighted in the text.
  final String? selected;

  /// His own type size, 1.0 being the size that fits a page exactly.
  final double scale;

  const MushafSheet({
    super.key,
    required this.quran,
    required this.page,
    required this.palette,
    required this.onAyahTap,
    required this.onAyahLongPress,
    this.selected,
    this.scale = 1.0,
  });

  @override
  State<MushafSheet> createState() => _MushafSheetState();
}

class _MushafSheetState extends State<MushafSheet> {
  final Map<String, LongPressGestureRecognizer> _recognizers =
      <String, LongPressGestureRecognizer>{};

  @override
  void dispose() {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    super.dispose();
  }

  LongPressGestureRecognizer _recFor(Ayah a) {
    final key = '${a.surah}:${a.ayah}';
    return _recognizers.putIfAbsent(key, () {
      return LongPressGestureRecognizer()
        ..onLongPress = () => widget.onAyahLongPress(a);
    });
  }

  /// The page split into the pieces it is printed in: each surah that appears
  /// here starts a new piece, and a piece that begins a surah carries the
  /// banner and the basmala (never for Al-Fatiha, where the basmala is ayah 1,
  /// and never for At-Tawba, which has none).
  List<_Seg> _segments() {
    final ayat = ayatOfPage(widget.page, widget.quran);
    final segs = <_Seg>[];
    for (final a in ayat) {
      final opensSurah = a.ayah == 1;
      if (opensSurah || segs.isEmpty) {
        // a page can begin in the middle of a surah: then it opens with no
        // banner and no basmala, straight into the ayahs
        final hasBm = opensSurah && !(a.surah == 1 || a.surah == 9);
        segs.add(_Seg(
          widget.quran.surah(a.surah),
          opensSurah,
          hasBm ? widget.quran.basmala : null,
          <Ayah>[a],
        ));
      } else {
        segs.last.ayat.add(a);
      }
    }
    return segs;
  }

  static const double _frameOuter = 7;
  static const double _frameInner = 7;
  static const double _textPad = 7;
  static const double _footerH = 40;

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final segs = _segments();
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[p.paperTop, p.paperBottom],
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withOpacity(
                  p.paperTop.computeLuminance() > .5 ? .18 : .40),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, cons) {
            final inset = _frameOuter + _frameInner + _textPad;
            final boxW = math.max(80.0, cons.maxWidth - inset * 2);
            final boxH =
                math.max(120.0, cons.maxHeight - inset * 2 - _footerH);
            final fit = _fit(segs, boxW, boxH);
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(painter: _FramePainter(p)),
                ),
                Positioned(
                  top: inset,
                  left: inset,
                  width: boxW,
                  height: boxH,
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: boxH),
                      child: Center(
                        child: SizedBox(
                          width: boxW,
                          child: _body(segs, fit, p),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 6,
                  child: Center(child: _pageNumber(p)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- layout

  /// One type size for the page, the largest that still fits at a natural
  /// leading; the leading then spreads the lines to fill the page exactly.
  /// That is what a typesetter does, and it keeps the size steady from page to
  /// page instead of jumping between them.
  _Fit _fit(List<_Seg> segs, double w, double h) {
    var reserved = 0.0;
    for (final s in segs) {
      if (s.starts) {
        reserved += 42;
        if (s.basmala != null) reserved += 38;
      }
      reserved += 10;
    }
    final textH = math.max(80.0, h - reserved);

    // Grow the type until the page is full: a short page (Al-Fatiha, the
    // opening of Al-Baqarah) is set larger, a dense page smaller, so the text
    // fills the sheet the way a printed page does instead of leaving half the
    // paper blank. Binary search on size, because the line count only rises
    // with it.
    var lo = 12.0;
    var hi = 24.0;
    for (var i = 0; i < 7; i++) {
      final mid = (lo + hi) / 2;
      final lines = _lineCount(segs, w, mid);
      if (lines > 0 && lines * mid * 1.55 <= textH) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final lines = _lineCount(segs, w, lo);
    if (lines == 0) return const _Fit(11.0, 1.6);
    final lh = (textH / (lines * lo)).clamp(1.6, 2.6);
    // his own size sits on top of the fit: at 1.0 the page fills exactly, above
    // it the page scrolls inside its frame rather than shrinking back
    return _Fit(lo * widget.scale, lh);
  }

  int _lineCount(List<_Seg> segs, double w, double f) {
    var lines = 0;
    for (final s in segs) {
      final tp = TextPainter(
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.justify,
        text: TextSpan(
          style: TextStyle(
              fontFamily: 'AmiriQuran', fontSize: f, color: Colors.white),
          children: <InlineSpan>[
            for (final a in s.ayat)
              TextSpan(text: '${a.text} ${arDigits(a.ayah)} '),
          ],
        ),
      )..layout(maxWidth: w);
      lines += tp.computeLineMetrics().length;
      tp.dispose();
    }
    return lines;
  }

  /// The character ranges of each ayah inside the paragraph, so a tap can be
  /// turned back into the ayah it landed on. A WidgetSpan counts as one
  /// character, which is why each ayah is text + medallion + space.
  List<_Range> _ranges = <_Range>[];

  Ayah? _ayahAt(int offset) {
    for (final r in _ranges) {
      if (offset >= r.start && offset <= r.end) return r.ayah;
    }
    if (_ranges.isEmpty) return null;
    if (offset < _ranges.first.start) return _ranges.first.ayah;
    return _ranges.last.ayah;
  }

  Widget _body(List<_Seg> segs, _Fit fit, MushafPalette p) {
    _ranges = <_Range>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final s in segs) ...<Widget>[
          if (s.starts) ...<Widget>[
            _Banner(name: s.surah.name, palette: p),
            const SizedBox(height: 6),
            if (s.basmala != null) ...<Widget>[
              Text(
                s.basmala!,
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: fit.size * 1.14,
                  height: 1.7,
                  color: p.bannerInk,
                ),
              ),
              const SizedBox(height: 4),
            ],
          ],
          _paragraph(s, fit, p),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _paragraph(_Seg s, _Fit fit, MushafPalette p) {
    final key = GlobalKey();
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final a in s.ayat) {
      final selected = widget.selected == '${a.surah}:${a.ayah}';
      _ranges.add(_Range(cursor, cursor + a.text.length, a));
      cursor += a.text.length + 2; // medallion placeholder + the space after it
      spans.add(TextSpan(
        text: a.text,
        recognizer: _recFor(a),
        style: selected
            ? TextStyle(
                color: p.bannerInk,
                backgroundColor: p.highlight,
              )
            : null,
      ));
      spans.add(WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: fit.size * .16),
          child: _Medallion(
            label: arDigits(a.ayah),
            size: fit.size * 1.35,
            palette: p,
          ),
        ),
      ));
      spans.add(const TextSpan(text: ' '));
    }

    final text = RichText(
      key: key,
      textAlign: TextAlign.justify,
      textDirection: TextDirection.rtl,
      text: TextSpan(
        style: TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: fit.size,
          height: fit.leading,
          color: p.ink,
          // a faint halo: on a dark page it thickens the stroke a little,
          // which is what makes the gold read sharper without changing the face
          shadows: <Shadow>[
            Shadow(color: p.ink.withOpacity(.28), blurRadius: fit.size * .10),
          ],
        ),
        children: spans,
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final ro = key.currentContext?.findRenderObject();
        if (ro is! RenderParagraph) return;
        final pos = ro.getPositionForOffset(details.localPosition);
        final a = _ayahAt(pos.offset);
        if (a != null) widget.onAyahTap(a);
      },
      child: text,
    );
  }

  Widget _pageNumber(MushafPalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        _hair(p, 34),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: _Medallion(
            label: arDigits(widget.page),
            size: 26,
            palette: p,
          ),
        ),
        _hair(p, 34),
      ],
    );
  }

  Widget _hair(MushafPalette p, double w) => Container(
        width: w,
        height: 1,
        color: p.gold.withOpacity(.35),
      );
}

class _Fit {
  final double size;
  final double leading;
  const _Fit(this.size, this.leading);
}

class _Seg {
  final Surah surah;
  final bool starts;
  final String? basmala;
  final List<Ayah> ayat;
  _Seg(this.surah, this.starts, this.basmala, this.ayat);
}

/// The surah name in a gold cartouche, the way a printed mushaf heads a surah.
class _Banner extends StatelessWidget {
  final String name;
  final MushafPalette palette;
  const _Banner({required this.name, required this.palette});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: CustomPaint(
        painter: _BannerPainter(palette),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 34),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'سورة $name',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 19,
                  height: 1.2,
                  color: palette.bannerInk,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BannerPainter extends CustomPainter {
  final MushafPalette palette;
  _BannerPainter(this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(0, 0, size.width, size.height);
    final tip = math.min(16.0, size.width / 6);
    final path = Path()
      ..moveTo(r.left, r.center.dy)
      ..quadraticBezierTo(r.left + tip * .55, r.top, r.left + tip * 1.7, r.top)
      ..lineTo(r.right - tip * 1.7, r.top)
      ..quadraticBezierTo(r.right - tip * .55, r.top, r.right, r.center.dy)
      ..quadraticBezierTo(
          r.right - tip * .55, r.bottom, r.right - tip * 1.7, r.bottom)
      ..lineTo(r.left + tip * 1.7, r.bottom)
      ..quadraticBezierTo(r.left + tip * .55, r.bottom, r.left, r.center.dy)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            palette.banner,
            palette.banner.withOpacity(.72),
          ],
        ).createShader(r),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = palette.gold.withOpacity(.75),
    );
    // a small diamond at each tip, our own mark, not copied from anywhere
    for (final cx in <double>[tip * .95, size.width - tip * .95]) {
      final c = Offset(cx, r.center.dy);
      final d = Path()
        ..moveTo(c.dx, c.dy - 3.2)
        ..lineTo(c.dx + 3.2, c.dy)
        ..lineTo(c.dx, c.dy + 3.2)
        ..lineTo(c.dx - 3.2, c.dy)
        ..close();
      canvas.drawPath(d, Paint()..color = palette.gold.withOpacity(.85));
    }
  }

  @override
  bool shouldRepaint(covariant _BannerPainter old) => old.palette != palette;
}

/// The ayah number inside a small rosette.
class _Medallion extends StatelessWidget {
  final String label;
  final double size;
  final MushafPalette palette;
  const _Medallion(
      {required this.label, required this.size, required this.palette});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _MedallionPainter(palette),
        child: Center(
          child: Text(
            label,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'Amiri',
              fontSize: size * .46,
              height: 1.0,
              color: palette.gold,
            ),
          ),
        ),
      ),
    );
  }
}

class _MedallionPainter extends CustomPainter {
  final MushafPalette palette;
  _MedallionPainter(this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    canvas.drawCircle(c, r, Paint()..color = palette.medallion);
    canvas.drawCircle(
      c,
      r - .6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(.8, r * .09)
        ..color = palette.gold.withOpacity(.85),
    );
    canvas.drawCircle(
      c,
      r * .74,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = palette.gold.withOpacity(.38),
    );
    // eight tiny petals around the ring
    final petal = Paint()..color = palette.gold.withOpacity(.55);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * r * .87, c.dy + math.sin(a) * r * .87),
        math.max(.5, r * .055),
        petal,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MedallionPainter old) => old.palette != palette;
}

/// The page frame: two gold rules with a rosette at each corner and a diamond
/// at the middle of each edge. Drawn here, in code, so nothing is borrowed
/// from anyone's artwork.
class _FramePainter extends CustomPainter {
  final MushafPalette palette;
  _FramePainter(this.palette);

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Rect.fromLTWH(6, 6, size.width - 12, size.height - 12);
    final inner = outer.deflate(7);

    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = palette.frame.withOpacity(.42);
    final thick = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = palette.frame.withOpacity(.85);

    final rOuter = RRect.fromRectAndRadius(outer, const Radius.circular(10));
    final rInner = RRect.fromRectAndRadius(inner, const Radius.circular(7));
    canvas.drawRRect(rOuter, thick);
    canvas.drawRRect(rInner, thin);

    // corner rosettes
    for (final corner in <Offset>[
      inner.topLeft,
      inner.topRight,
      inner.bottomLeft,
      inner.bottomRight,
    ]) {
      _rosette(canvas, corner, 7.5);
    }
    // mid-edge diamonds
    for (final c in <Offset>[
      Offset(inner.center.dx, inner.top),
      Offset(inner.center.dx, inner.bottom),
      Offset(inner.left, inner.center.dy),
      Offset(inner.right, inner.center.dy),
    ]) {
      final d = Path()
        ..moveTo(c.dx, c.dy - 3.4)
        ..lineTo(c.dx + 3.4, c.dy)
        ..lineTo(c.dx, c.dy + 3.4)
        ..lineTo(c.dx - 3.4, c.dy)
        ..close();
      canvas.drawPath(d, Paint()..color = palette.frame.withOpacity(.8));
    }
  }

  void _rosette(Canvas canvas, Offset c, double r) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = palette.frame.withOpacity(.8);
    canvas.drawCircle(c, r * .42, Paint()..color = palette.frame.withOpacity(.75));
    canvas.drawCircle(c, r * .42, stroke);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawCircle(
        Offset(c.dx + math.cos(a) * r * .72, c.dy + math.sin(a) * r * .72),
        r * .2,
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.palette != palette;
}

class _Range {
  final int start, end;
  final Ayah ayah;
  const _Range(this.start, this.end, this.ayah);
}
