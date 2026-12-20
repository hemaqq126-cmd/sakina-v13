import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart' show gold, ivory, muted, ink;
import 'quran.dart';

/// The mushaf section: the 114 surahs, the reading page, and the place he
/// stopped. The text comes from the bundled Tanzil files through [QuranText];
/// nothing here types a letter of it.
class MushafPage extends StatefulWidget {
  final QuranText? quran;
  const MushafPage({super.key, required this.quran});

  @override
  State<MushafPage> createState() => _MushafPageState();
}

class _MushafPageState extends State<MushafPage> {
  int? _surah;
  final _scroll = ScrollController();
  double _restoreOffset = 0;

  bool _noticeOn = false;
  Timer? _noticeTimer;
  DateTime _lastNotice = DateTime.fromMillisecondsSinceEpoch(0);

  bool _restored = false;

  void _applyRestore() {
    if (_restored || _restoreOffset <= 0 || !_scroll.hasClients) return;
    final max = _scroll.position.maxScrollExtent;
    if (max <= 0) return;
    _scroll.jumpTo(math.min(_restoreOffset, max));
    _restored = true;
  }

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    final p = await SharedPreferences.getInstance();
    final s = p.getInt('mushaf_surah');
    if (!mounted) return;
    setState(() {
      _surah = (s == null || s < 1 || s > 114) ? null : s;
      _restoreOffset = p.getDouble('mushaf_offset_${s ?? 1}') ?? 0;
      _restored = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyRestore());
  }

  Future<void> _remember(int surah, double offset) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('mushaf_surah', surah);
    await p.setDouble('mushaf_offset_$surah', offset);
  }

  void _open(int surah) {
    setState(() {
      _surah = surah;
      _restoreOffset = 0;
      _restored = false;
    });
    SharedPreferences.getInstance().then((p) {
      if (!mounted) return;
      setState(() => _restoreOffset = p.getDouble('mushaf_offset_$surah') ?? 0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _applyRestore());
    });
  }

  /// Called by the physics when he flicks hard. Slows the scroll, and says one
  /// quiet line — never more than once every few seconds, and never a scold.
  // the physics calls this while the scroll is settling, so the state change is
  // put off to the end of the frame instead of landing in the middle of one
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
    _noticeTimer?.cancel();
    if (_surah != null && _scroll.hasClients) {
      _remember(_surah!, _scroll.offset);
    }
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quran;
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF11291F), ink, Color(0xFF050B08)]),
      ),
      child: SafeArea(
        child: q == null
            ? const Center(child: CircularProgressIndicator(color: gold))
            : (_surah == null ? _index(q) : _reader(q, _surah!)),
      ),
    );
  }

  // ---------------------------------------------------------------- index
  Widget _index(QuranText q) {
    return Column(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Text('المصحف',
                    style: TextStyle(
                        color: ivory, fontSize: 22, fontWeight: FontWeight.w600)),
              ),
              Text('١١٤ سورة',
                  style: TextStyle(color: muted, fontSize: 12)),
            ],
          ),
        ),
        if (_surah != null) const SizedBox.shrink(),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            itemCount: q.surahs.length,
            separatorBuilder: (_, __) => Divider(
                height: 1, color: gold.withOpacity(.08)),
            itemBuilder: (c, i) {
              final s = q.surahs[i];
              return ListTile(
                onTap: () => _open(s.index),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                leading: _Medallion('${s.index}', size: 34),
                title: Text(s.name,
                    textAlign: TextAlign.right,
                    style: const TextStyle(
                        fontFamily: 'Amiri',
                        color: ivory,
                        fontSize: 21,
                        height: 1.4)),
                subtitle: Text('${s.origin} · ${s.ayahs} آية',
                    textAlign: TextAlign.right,
                    style: const TextStyle(color: muted, fontSize: 11)),
                trailing: const Icon(Icons.chevron_left, color: gold, size: 18),
              );
            },
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- reader
  Widget _reader(QuranText q, int surah) {
    final opened = q.open(surah);
    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n is ScrollEndNotification) {
              _remember(surah, n.metrics.pixels);
            }
            return false;
          },
          child: ListView(
            controller: _scroll,
            physics: ReverentScrollPhysics(onFastFling: _onFastFling),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () {
                          if (_scroll.hasClients) {
                            _remember(surah, _scroll.offset);
                          }
                          setState(() => _surah = null);
                        },
                        icon: const Icon(Icons.arrow_forward_rounded,
                            color: gold, size: 20),
                      ),
                      const Spacer(),
                      Text('سورة ${opened.surah.name}',
                          style: const TextStyle(
                              fontFamily: 'Amiri',
                              color: ivory,
                              fontSize: 22)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${opened.surah.origin} · ${opened.surah.ayahs} آية',
                      style: const TextStyle(color: muted, fontSize: 11)),
                  const SizedBox(height: 10),
                  Container(height: 1, color: gold.withOpacity(.18)),
                  if (opened.basmala != null) ...[
                    const SizedBox(height: 14),
                    Text(opened.basmala!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontFamily: 'Amiri',
                            color: ivory,
                            fontSize: 20,
                            height: 1.9)),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
              // the surah runs on as one page, the way a mushaf reads, with the
              // ayah number sitting in the text instead of starting a new line
              RichText(
                textAlign: TextAlign.justify,
                textDirection: TextDirection.rtl,
                text: TextSpan(
                  style: const TextStyle(
                      fontFamily: 'Amiri',
                      color: ivory,
                      fontSize: 22,
                      height: 2.05),
                  children: [
                    for (final a in opened.ayahs) ...[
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D211A).withOpacity(.92),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: gold.withOpacity(.28)),
                  ),
                  child: const Text('تمهّل، هذا كلام الله',
                      style: TextStyle(
                          color: gold,
                          fontSize: 13,
                          fontFamily: 'Amiri',
                          height: 1.4)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Scroll physics that eases off a hard flick. It never blocks the scroll — it
/// only takes the speed out of it — and it leaves ordinary reading untouched.
class ReverentScrollPhysics extends ClampingScrollPhysics {
  final VoidCallback onFastFling;
  const ReverentScrollPhysics(
      {super.parent, required this.onFastFling});

  static const double threshold = 2600;

  @override
  ReverentScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      ReverentScrollPhysics(parent: buildParent(ancestor), onFastFling: onFastFling);

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    if (velocity.abs() > threshold) {
      onFastFling();
      return super
          .createBallisticSimulation(position, velocity * 0.38);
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
        child: Text(label,
            style: TextStyle(
                color: gold,
                fontSize: size * 0.40,
                fontFamily: 'Amiri',
                height: 1.0)),
      );
}
