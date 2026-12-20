import 'dart:convert';

import 'package:flutter/material.dart';

import 'adhkar_data.dart';
import 'ayat_data.dart';
import 'khatma.dart';
import 'main.dart' show ink, gold, ivory, muted;
import 'mushaf_pages.dart' show arDigits;

/// Today's share of the khatma: how many pages, which pages, and how far along
/// he is. Tapping it opens the mushaf at the first page of the portion.
class KhatmaCard extends StatelessWidget {
  final KhatmaPortion portion;
  final VoidCallback onTap;
  const KhatmaCard({super.key, required this.portion, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = portion;
    final done = p.finished;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.03),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withOpacity(.18)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.auto_stories_outlined, color: gold, size: 16),
                const SizedBox(width: 8),
                const Text('وِرد اليوم',
                    style: TextStyle(color: ivory, fontSize: 13)),
                const Spacer(),
                Text('يوم ${arDigits(p.dayIndex + 1)} من ٣٠',
                    style: const TextStyle(color: muted, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              done
                  ? 'خلّصت الختمة، تقبّل الله'
                  : 'وردك النهاردة: ${arDigits(p.pages)} صفحة — من صفحة '
                      '${arDigits(p.startPage)} لـ ${arDigits(p.endPage)}',
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontFamily: 'Amiri',
                  color: ivory,
                  fontSize: 15,
                  height: 1.6),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: p.dayProgress,
                minHeight: 5,
                backgroundColor: Colors.white.withOpacity(.06),
                valueColor: AlwaysStoppedAnimation<Color>(gold.withOpacity(.85)),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                const Text('الختمة',
                    style: TextStyle(color: muted, fontSize: 11)),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: p.overall,
                      minHeight: 3,
                      backgroundColor: Colors.white.withOpacity(.05),
                      valueColor:
                          AlwaysStoppedAnimation<Color>(gold.withOpacity(.45)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${arDigits(p.readPages)} من ٦٠٤',
                    style: const TextStyle(color: gold, fontSize: 11)),
              ],
            ),
            if (p.behind > 0 && !done) ...[
              const SizedBox(height: 8),
              Text(
                  'متأخر ${arDigits(p.behind)} صفحة — ضمّيتهم على ورد النهاردة '
                  'علشان تخلص في ٣٠ يوم',
                  style: const TextStyle(color: muted, fontSize: 11, height: 1.6)),
            ],
            if (p.overdue && !done) ...[
              const SizedBox(height: 8),
              const Text('الـ٣٠ يوم خلصوا — ابدأ ختمة جديدة من الإعدادات',
                  style: TextStyle(color: muted, fontSize: 11)),
            ],
            if (!done) ...[
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  const Text('افتح المصحف على وردك',
                      style: TextStyle(color: gold, fontSize: 11)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_left, color: gold.withOpacity(.8), size: 14),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One ayah a day, quiet: text and reference, nothing else.
class AyahCard extends StatelessWidget {
  final Ayah ayah;
  const AyahCard({super.key, required this.ayah});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF122A22), Color(0xFF0A1712)],
          ),
          border: Border.all(color: gold.withOpacity(.12)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              ayah.text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Amiri',
                color: ivory,
                fontSize: 21,
                height: 1.9,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              ayah.reference,
              textAlign: TextAlign.center,
              style: TextStyle(color: gold.withOpacity(.8), fontSize: 11),
            ),
          ],
        ),
      );
}

/// Morning and evening adhkar, each with its own counter, word for word from
/// the dataset and with the hadith source under it.
class AdhkarPage extends StatefulWidget {
  final Map<String, int> done;
  final void Function(String key, int count, int target) onCount;
  final VoidCallback onReset;
  const AdhkarPage(
      {super.key,
      required this.done,
      required this.onCount,
      required this.onReset});

  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  bool morning = true;

  @override
  Widget build(BuildContext context) {
    final items = morning ? morningAdhkar : eveningAdhkar;
    final prefix = morning ? 'm' : 'e';
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF11291F), ink, Color(0xFF050B08)]),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  const Text('الأذكار',
                      style: TextStyle(
                          color: ivory,
                          fontSize: 22,
                          fontWeight: FontWeight.w600)),
                  const Spacer(),
                  TextButton(
                    onPressed: widget.onReset,
                    style: TextButton.styleFrom(foregroundColor: muted),
                    child: const Text('تصفير', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  _tab('الصباح', true),
                  const SizedBox(width: 8),
                  _tab('المساء', false),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, i) {
                  final item = items[i];
                  final key = '$prefix:$i';
                  final done = widget.done[key] ?? 0;
                  final complete = done >= item.count;
                  return Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.03),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                          color: complete
                              ? gold.withOpacity(.45)
                              : gold.withOpacity(.10)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          item.text,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontFamily: 'Amiri',
                              color: ivory,
                              fontSize: 19,
                              height: 1.9),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: complete
                                    ? gold.withOpacity(.20)
                                    : Colors.white.withOpacity(.05),
                              ),
                              child: Text('$done / ${item.count}',
                                  style: TextStyle(
                                      color: complete ? gold : muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ),
                            const Spacer(),
                            IconButton(
                              onPressed: () => widget.onCount(
                                  key, done, item.count),
                              icon: Icon(
                                  complete
                                      ? Icons.check_circle
                                      : Icons.add_circle_outline,
                                  color: complete ? gold : gold.withOpacity(.75)),
                              tooltip: 'زد واحد',
                            ),
                          ],
                        ),
                        if (item.source.isNotEmpty)
                          Text(
                            item.source,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                                color: muted.withOpacity(.85),
                                fontSize: 10,
                                height: 1.6),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, bool isMorning) => Expanded(
        child: GestureDetector(
          onTap: () => setState(() => morning = isMorning),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: morning == isMorning
                  ? gold.withOpacity(.14)
                  : Colors.white.withOpacity(.03),
              border: Border.all(
                  color: morning == isMorning
                      ? gold.withOpacity(.45)
                      : gold.withOpacity(.10)),
            ),
            child: Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: morning == isMorning ? gold : muted,
                    fontSize: 13,
                    fontWeight: FontWeight.w600)),
          ),
        ),
      );
}

/// The per-day counts, stored as JSON in one preference key. Kept here beside
/// the counters so the shape never drifts between reading and writing.
String encodeDays(Map<String, int> days) => jsonEncode(days);

Map<String, int> decodeDays(String? raw) {
  if (raw == null || raw.isEmpty) return <String, int>{};
  try {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    return m.map((k, v) => MapEntry(k, (v as num).toInt()));
  } catch (_) {
    return <String, int>{};
  }
}
