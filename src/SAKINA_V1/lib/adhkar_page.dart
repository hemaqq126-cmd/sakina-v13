import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_data.dart';
import 'mushaf_pages.dart' show arDigits;
import 'mushaf_sheet.dart' show MushafPalette, MushafTheme;

/// The palette the mushaf is using, so the adhkar screen reads in the same one.
final ValueNotifier<MushafTheme> appPalette =
    ValueNotifier<MushafTheme>(MushafTheme.green);

/// The adhkar, one at a time: the dhikr fills the card, a big counter under it
/// takes the taps, and «عدد مرات الذكر» / «إجمالي الأذكار» say where he is.
///
/// The words are the dataset's, unchanged, with its hadith source. The
/// مختصرة / الكاملة switch shows the dhikr alone or the dhikr with its source
/// and virtue under it: this dataset carries one wording per dhikr, so the
/// switch never invents a second one.
class AdhkarPage extends StatefulWidget {
  final Map<String, int> done;
  final void Function(String key, int count, int target) onCount;
  final VoidCallback onReset;

  /// Only the screenshot harness passes these; the app leaves them null and
  /// the page restores its own position from the saved prefs.
  final int? initialList, initialIndex;
  final bool? initialFull;
  const AdhkarPage(
      {super.key,
      required this.done,
      required this.onCount,
      required this.onReset,
      this.initialList,
      this.initialIndex,
      this.initialFull});

  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  int _list = 0; // 0 morning, 1 evening
  int _index = 0;
  bool _full = false;
  final ScrollController _scroll = ScrollController();
  Timer? _advance;

  static const List<List<AdhkarItem>> _sets = <List<AdhkarItem>>[
    morningAdhkar,
    eveningAdhkar,
  ];

  List<AdhkarItem> get _items => _sets[_list];
  AdhkarItem get _item => _items[_index.clamp(0, _items.length - 1)];

  String get _key => '${_list == 0 ? 'm' : 'e'}_$_index';
  int get _count => widget.done[_key] ?? 0;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _list = widget.initialList ??
          (p.getInt('adhkar_list') ?? 0).clamp(0, _sets.length - 1);
      _full = widget.initialFull ?? (p.getBool('adhkar_full') ?? false);
      final saved = widget.initialIndex ?? (p.getInt('adhkar_pos_$_list') ?? 0);
      _index = saved.clamp(0, _sets[_list].length - 1);
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('adhkar_list', _list);
    await p.setInt('adhkar_pos_$_list', _index);
    await p.setBool('adhkar_full', _full);
  }

  void _go(int delta) {
    _advance?.cancel();
    final next = (_index + delta).clamp(0, _items.length - 1);
    if (next == _index) return;
    setState(() => _index = next);
    _save();
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// One tap on the big counter: adds one, never past the dhikr's count.
  ///
  /// When the tap finishes the dhikr, the next one comes up by itself a beat
  /// later, so the whole set is one run of taps and «التالي» is only there for
  /// going back or skipping. The beat lets the ring close and the count read
  /// its last number before the card changes under his finger.
  void _tap(bool done) {
    if (done) return;
    final next = (_count + 1).clamp(0, _item.count);
    widget.onCount(_key, next, _item.count);
    if (next >= _item.count) _armAdvance();
  }

  void _armAdvance() {
    _advance?.cancel();
    _advance = Timer(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      if (_index >= _items.length - 1) return; // the last one stays put
      _go(1);
    });
  }

  void _setList(int list) {
    _advance?.cancel();
    setState(() {
      _list = list;
      _index = 0;
    });
    _save();
  }

  /// How many of the set are finished (a dhikr counts as finished at its count).
  int get _setDone {
    var n = 0;
    for (var i = 0; i < _items.length; i++) {
      final k = '${_list == 0 ? 'm' : 'e'}_$i';
      if ((widget.done[k] ?? 0) >= _items[i].count) n++;
    }
    return n;
  }

  @override
  void dispose() {
    _advance?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MushafTheme>(
      valueListenable: appPalette,
      builder: (context, theme, _) {
        final p = MushafPalette.of(theme);
        final done = _count >= _item.count;
        return Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[p.paperTop, p.paperBottom],
            ),
          ),
          child: SafeArea(
            child: Column(
              children: <Widget>[
                _topBar(p),
                _toggle(p),
                Expanded(child: _card(p, done)),
                _counters(p),
                _counterButton(p, done),
                _nav(p),
              ],
            ),
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------------ chrome

  Widget _topBar(MushafPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text('الأذكار',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: p.ink, fontSize: 22, fontWeight: FontWeight.w600)),
          ),
          for (var i = 0; i < _sets.length; i++) ...<Widget>[
            GestureDetector(
              onTap: () => _setList(i),
              child: Container(
                margin: const EdgeInsets.only(left: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color:
                      _list == i ? p.gold.withOpacity(.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                      color: p.gold.withOpacity(_list == i ? .7 : .28)),
                ),
                child: Text(i == 0 ? 'الصباح' : 'المساء',
                    style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 13,
                        height: 1.2,
                        color: _list == i ? p.gold : p.ink.withOpacity(.7))),
              ),
            ),
          ],
          IconButton(
            tooltip: 'تصفير الأذكار',
            onPressed: widget.onReset,
            icon: Icon(Icons.refresh_rounded, color: p.gold, size: 18),
          ),
        ],
      ),
    );
  }

  Widget _toggle(MushafPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _seg(
              p,
              'الأذكار المختصرة',
              !_full,
              () {
                setState(() => _full = false);
                _save();
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _seg(
              p,
              'الأذكار الكاملة',
              _full,
              () {
                setState(() => _full = true);
                _save();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _seg(MushafPalette p, String label, bool on, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? p.gold.withOpacity(.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.gold.withOpacity(on ? .7 : .25)),
        ),
        child: Text(label,
            style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 13,
                height: 1.2,
                color: on ? p.gold : p.ink.withOpacity(.6))),
      ),
    );
  }

  // -------------------------------------------------------------------- card

  Widget _card(MushafPalette p, bool done) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Container(
        decoration: BoxDecoration(
          color: p.paperBottom.withOpacity(.55),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.gold.withOpacity(.45), width: 1.2),
        ),
        child: Scrollbar(
          controller: _scroll,
          child: LayoutBuilder(
            builder: (BuildContext ctx, BoxConstraints c) =>
                SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: c.maxHeight - 36),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text(
                      _item.text,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: _item.text.length > 500 ? 17 : 21,
                        height: 1.95,
                        color: p.ink,
                      ),
                    ),
                    if (_full) ...<Widget>[
                      const SizedBox(height: 16),
                      Divider(color: p.gold.withOpacity(.25), height: 1),
                      const SizedBox(height: 12),
                      Text(
                        _item.source,
                        textAlign: TextAlign.right,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.8,
                          color: p.ink.withOpacity(.62),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- counters

  Widget _metric(MushafPalette p, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(value,
            textDirection: TextDirection.rtl,
            style: TextStyle(
                color: p.gold, fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text(label,
            textDirection: TextDirection.rtl,
            style: TextStyle(color: p.ink.withOpacity(.55), fontSize: 11)),
      ],
    );
  }

  Widget _counters(MushafPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 6, 30, 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          _metric(p, 'إجمالي الأذكار',
              '${arDigits(_setDone)} من ${arDigits(_items.length)}'),
          _metric(p, 'عدد مرات الذكر',
              '${arDigits(_count)} من ${arDigits(_item.count)}'),
        ],
      ),
    );
  }

  Widget _counterButton(MushafPalette p, bool done) {
    return GestureDetector(
      onTap: () => _tap(done),
      child: SizedBox(
        width: 132,
        height: 132,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            CustomPaint(
              size: const Size(132, 132),
              painter: _RingPainter(p, (_count / _item.count).clamp(0.0, 1.0)),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                // «0 / 1» inside an RTL paragraph is reordered by bidi and
                // reads as «1 / 0»: the counter looked like it was one ahead of
                // «عدد مرات الذكر» beside it. The same «x من y» wording in both
                // places cannot be read two ways.
                Text('${arDigits(_count)} من ${arDigits(_item.count)}',
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                        color: p.gold,
                        fontSize: 24,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('دوس',
                    style:
                        TextStyle(color: p.ink.withOpacity(.55), fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _nav(MushafPalette p) {
    final atStart = _index == 0;
    final atEnd = _index >= _items.length - 1;
    // disabled arrows read as grey, not as pale green text
    const disabled = Color(0xFF9AA79F);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          TextButton.icon(
            onPressed: atStart ? null : () => _go(-1),
            icon: Icon(Icons.chevron_right,
                color: atStart ? disabled : p.gold, size: 18),
            label: Text('السابق',
                style: TextStyle(
                    color: atStart ? disabled : p.gold, fontSize: 13)),
          ),
          Text('${arDigits(_index + 1)} / ${arDigits(_items.length)}',
              textDirection: TextDirection.ltr,
              style: TextStyle(color: p.ink.withOpacity(.5), fontSize: 12)),
          TextButton.icon(
            onPressed: atEnd ? null : () => _go(1),
            icon: Icon(Icons.chevron_left,
                color: atEnd ? disabled : p.gold, size: 18),
            label: Text('التالي',
                style:
                    TextStyle(color: atEnd ? disabled : p.gold, fontSize: 13)),
          ),
        ],
      ),
    );
  }
}

/// The ring around the counter: how much of this dhikr is done.
class _RingPainter extends CustomPainter {
  final MushafPalette palette;
  final double progress;
  _RingPainter(this.palette, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 4;
    canvas.drawCircle(c, r, Paint()..color = palette.medallion.withOpacity(.5));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = palette.gold.withOpacity(.35),
    );
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -1.5708,
        6.28318 * progress,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.4
          ..strokeCap = StrokeCap.round
          ..color = palette.gold,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.palette != palette;
}
