import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'main.dart' show ink, deep, gold, ivory, muted;

/// The one place in the app that touches the network: the download counter,
/// read straight from the public GitHub API. Everything else stays offline.
const String statsRepo = 'hemaqq126-cmd/sakina-v13';
const String statsUrl = 'https://api.github.com/repos/$statsRepo/releases';

class ReleaseStat {
  final String tag;
  final int downloads;
  final DateTime? published;

  const ReleaseStat(
      {required this.tag, required this.downloads, this.published});
}

class Stats {
  final int total;
  final List<ReleaseStat> releases;
  final DateTime? fetchedAt;

  const Stats(
      {required this.total, required this.releases, this.fetchedAt});

  /// Sums what each release's assets were downloaded, newest release first.
  factory Stats.fromApi(String body) {
    final raw = jsonDecode(body);
    final list = <ReleaseStat>[];
    if (raw is List) {
      for (final r in raw) {
        if (r is! Map) continue;
        var sum = 0;
        final assets = r['assets'];
        if (assets is List) {
          for (final a in assets) {
            if (a is Map) {
              final n = a['download_count'];
              if (n is int) sum += n;
            }
          }
        }
        final date = r['published_at'] is String
            ? DateTime.tryParse(r['published_at'] as String)
            : null;
        list.add(ReleaseStat(
            tag: (r['tag_name'] ?? r['name'] ?? '—').toString(),
            downloads: sum,
            published: date));
      }
    }
    list.sort((a, b) {
      final da = a.published, db = b.published;
      if (da == null && db == null) return 0;
      if (da == null) return 1;
      if (db == null) return -1;
      return db.compareTo(da);
    });
    final total = list.fold<int>(0, (s, r) => s + r.downloads);
    return Stats(total: total, releases: list, fetchedAt: DateTime.now());
  }

  String toCache() => jsonEncode({
        'total': total,
        'fetchedAt': fetchedAt?.toIso8601String(),
        'releases': [
          for (final r in releases)
            {
              'tag': r.tag,
              'downloads': r.downloads,
              'published': r.published?.toIso8601String(),
            }
        ],
      });

  static Stats? fromCache(String body) {
    try {
      final m = jsonDecode(body);
      if (m is! Map) return null;
      final list = <ReleaseStat>[];
      final rs = m['releases'];
      if (rs is List) {
        for (final r in rs) {
          if (r is Map) {
            list.add(ReleaseStat(
              tag: (r['tag'] ?? '—').toString(),
              downloads: r['downloads'] is int ? r['downloads'] as int : 0,
              published: r['published'] is String
                  ? DateTime.tryParse(r['published'] as String)
                  : null,
            ));
          }
        }
      }
      return Stats(
        total: m['total'] is int ? m['total'] as int : 0,
        releases: list,
        fetchedAt: m['fetchedAt'] is String
            ? DateTime.tryParse(m['fetchedAt'] as String)
            : null,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Reads the last saved numbers. Used before the network answers, and when
/// there is no network at all.
Future<Stats?> cachedStats() async {
  final p = await SharedPreferences.getInstance();
  final body = p.getString('stats_cache');
  if (body == null) return null;
  return Stats.fromCache(body);
}

Future<void> saveStats(Stats s) async {
  final p = await SharedPreferences.getInstance();
  await p.setString('stats_cache', s.toCache());
}

/// One call, no key: unauthenticated GitHub allows 60 an hour, far more than
/// this screen will ever use. Throws when the phone cannot reach it.
Future<Stats> fetchStats() async {
  final res = await http.get(
    Uri.parse(statsUrl),
    headers: const {
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'sakina-app',
    },
  ).timeout(const Duration(seconds: 12));
  if (res.statusCode != 200) {
    throw Exception('github ${res.statusCode}');
  }
  final s = Stats.fromApi(utf8.decode(res.bodyBytes));
  await saveStats(s);
  return s;
}

class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  Stats? _stats;
  bool _loading = true;
  bool _offline = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cached = await cachedStats();
    if (mounted && cached != null) {
      setState(() => _stats = cached);
    }
    try {
      final fresh = await fetchStats();
      if (!mounted) return;
      setState(() {
        _stats = fresh;
        _offline = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _offline = true;
        _loading = false;
      });
    }
  }

  String _date(DateTime? d) {
    if (d == null) return '';
    const months = [
      'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
      'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    return Scaffold(
      backgroundColor: ink,
      appBar: AppBar(
        backgroundColor: ink,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: gold),
        title: const Text('الداش بورد',
            style: TextStyle(
                color: ivory, fontSize: 17, fontWeight: FontWeight.w600)),
      ),
      body: RefreshIndicator(
        color: gold,
        backgroundColor: deep,
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            const Text('كام واحد نزّل التطبيق',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 13)),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 30),
              decoration: BoxDecoration(
                color: deep,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: gold.withOpacity(.22)),
              ),
              child: Column(
                children: [
                  Text(s == null ? '—' : '${s.total}',
                      style: const TextStyle(
                          color: gold,
                          fontSize: 58,
                          height: 1.05,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  const Text('تنزيل',
                      style: TextStyle(color: muted, fontSize: 13)),
                ],
              ),
            ),
            if (_offline) ...[
              const SizedBox(height: 14),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: deep,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: gold.withOpacity(.18)),
                ),
                child: Text(
                  s == null
                      ? 'مفيش نت دلوقتي، والأرقام مش متسجلة على الجهاز لسه. جرّب تفتح الشاشة والنت شغال مرة واحدة.'
                      : 'مفيش نت دلوقتي، دي آخر أرقام وصلت${s.fetchedAt == null ? '' : ' (${_date(s.fetchedAt)})'}. اسحب لتحت تحدّث لما النت يرجع.',
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: muted, fontSize: 12, height: 1.6),
                ),
              ),
            ],
            if (_loading) ...[
              const SizedBox(height: 26),
              const Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 1.6, color: gold),
                ),
              ),
            ],
            if (s != null && s.releases.isNotEmpty) ...[
              const SizedBox(height: 22),
              const Text('الإصدارات',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: ivory, fontSize: 13)),
              const SizedBox(height: 8),
              for (final r in s.releases)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: deep,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: gold.withOpacity(.14)),
                  ),
                  child: Row(
                    children: [
                      Text('${r.downloads}',
                          style: const TextStyle(
                              color: gold, fontSize: 15)),
                      const SizedBox(width: 6),
                      const Icon(Icons.download_rounded,
                          size: 13, color: muted),
                      const Spacer(),
                      Text(r.tag,
                          style: const TextStyle(
                              color: ivory, fontSize: 13)),
                      const SizedBox(width: 10),
                      Text(_date(r.published),
                          style:
                              const TextStyle(color: muted, fontSize: 11)),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              const Text(
                'الأرقام من صفحة إصدارات التطبيق على جيت هاب. التطبيق نفسه بيفضل شغال من غير نت.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted, fontSize: 11, height: 1.6),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
