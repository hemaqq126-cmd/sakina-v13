import 'dart:convert';

import 'package:flutter/material.dart';

import 'ayat_data.dart';
import 'khatma.dart';
import 'main.dart' show gold, ivory, muted, paperAlt, hairline;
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
          color: paperAlt,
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
                backgroundColor: hairline,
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
                      backgroundColor: hairline,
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
          color: paperAlt,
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

/// The per-day counts, stored as JSON in one preference key.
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
