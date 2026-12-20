import 'dart:convert';

import 'package:flutter/material.dart';

import 'adhkar_data.dart';
import 'ayat_data.dart';
import 'daily.dart';
import 'main.dart' show ink, emerald, gold, ivory, muted;

/// The wird: today's dhikr against the daily target, and what he missed
/// yesterday, quietly. No badge, no pop-up.
class WirdCard extends StatelessWidget {
  final int today, target, missed;
  const WirdCard(
      {super.key,
      required this.today,
      required this.target,
      required this.missed});

  @override
  Widget build(BuildContext context) {
    final p = target <= 0 ? 0.0 : (today / target).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.03),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold.withOpacity(.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.spa_outlined, color: gold, size: 16),
              const SizedBox(width: 8),
              const Text('وِرد اليوم',
                  style: TextStyle(color: ivory, fontSize: 13)),
              const Spacer(),
              Text('$today / $target',
                  style: const TextStyle(
                      color: gold, fontSize: 14, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: p,
              minHeight: 5,
              backgroundColor: Colors.white.withOpacity(.06),
              valueColor: AlwaysStoppedAnimation<Color>(gold.withOpacity(.8)),
            ),
          ),
          if (missed > 0) ...[
            const SizedBox(height: 8),
            Text('فاتك أمس $missed، تقدر تقضيه النهارده',
                style: const TextStyle(color: muted, fontSize: 11)),
          ],
        ],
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

/// Week and month at a glance: bars, totals, and how many days he showed up.
class ProgressPage extends StatelessWidget {
  final Map<String, int> days;
  final DateTime now;
  const ProgressPage({super.key, required this.days, required this.now});

  @override
  Widget build(BuildContext context) {
    final week = Daily.lastDays(days, now, 7);
    final month = Daily.lastDays(days, now, 30);
    final weekTotal = week.fold<int>(0, (a, b) => a + b);
    final monthTotal = month.fold<int>(0, (a, b) => a + b);
    final weekActive = week.where((v) => v > 0).length;
    final monthActive = month.where((v) => v > 0).length;
    final streak = Daily.streak(days, now);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF11291F), ink, Color(0xFF050B08)]),
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            const Text('إنجازك',
                style: TextStyle(
                    color: ivory, fontSize: 22, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            _stat('تتابع', '$streak يوم'),
            const SizedBox(height: 10),
            _stat('آخر ٧ أيام', '$weekTotal · $weekActive/7 يوم'),
            const SizedBox(height: 10),
            _stat('آخر ٣٠ يوم', '$monthTotal · $monthActive/30 يوم'),
            const SizedBox(height: 22),
            const Text('آخر ٧ أيام',
                style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 10),
            _bars(week, 7),
            const SizedBox(height: 22),
            const Text('آخر ٣٠ يوم',
                style: TextStyle(color: muted, fontSize: 12)),
            const SizedBox(height: 10),
            _bars(month, 30),
            const SizedBox(height: 26),
            const Text(
              'الأرقام وسيلة للمتابعة فقط؛ وليست مقياسًا لقبول العبادة أو الإخلاص.',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, height: 1.9, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(String label, String value) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: emerald.withOpacity(.45),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withOpacity(.2)),
        ),
        child: Row(
          children: [
            Text(value,
                style: const TextStyle(
                    color: gold, fontSize: 22, fontWeight: FontWeight.w300)),
            const Spacer(),
            Text(label, style: const TextStyle(color: ivory, fontSize: 13)),
          ],
        ),
      );

  Widget _bars(List<int> values, int count) {
    final maxV = values.fold<int>(1, (a, b) => b > a ? b : a);
    return SizedBox(
      height: 78,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < values.length; i++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: count > 10 ? 1 : 3),
                child: Container(
                  height: 8 + (values[i] / maxV) * 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(4),
                    color: values[i] == 0
                        ? Colors.white.withOpacity(.05)
                        : gold.withOpacity(.28 + .55 * (values[i] / maxV)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Encodes and decodes the per-day map for shared_preferences.
String encodeDays(Map<String, int> days) => jsonEncode(days);

Map<String, int> decodeDays(String? raw) {
  if (raw == null || raw.isEmpty) return <String, int>{};
  try {
    final m = jsonDecode(raw);
    if (m is Map) {
      return m.map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    }
  } catch (_) {}
  return <String, int>{};
}
