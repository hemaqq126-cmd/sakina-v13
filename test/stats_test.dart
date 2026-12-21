import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/stats.dart';

const _sample = '''
[
  {"tag_name": "v1.3.1", "published_at": "2026-12-18T20:10:00Z",
   "assets": [{"name": "sakina-arm64.apk", "download_count": 7}]},
  {"tag_name": "v1.4.0", "published_at": "2026-12-20T00:20:00Z",
   "assets": [{"name": "sakina-v1.4.0-arm64.apk", "download_count": 3},
              {"name": "sakina-v1.4.0-universal.apk", "download_count": 2}]}
]
''';

void main() {
  test('the total is every asset of every release added up', () {
    final s = Stats.fromApi(_sample);
    expect(s.total, 12);
    expect(s.releases.length, 2);
    // newest release first
    expect(s.releases.first.tag, 'v1.4.0');
    expect(s.releases.first.downloads, 5);
    expect(s.releases.last.downloads, 7);
  });

  test('the last numbers survive a restart, so the screen is never blank', () {
    final s = Stats.fromApi(_sample);
    final again = Stats.fromCache(s.toCache());
    expect(again, isNotNull);
    expect(again!.total, 12);
    expect(again.releases.first.tag, 'v1.4.0');
    expect(again.fetchedAt, isNotNull);
  });

  test('a broken cache reads as no numbers instead of crashing', () {
    expect(Stats.fromCache('not json'), isNull);
  });

  test('a release with no assets counts as zero, not as a hole', () {
    final s = Stats.fromApi('[{"tag_name":"v0","assets":[]}]');
    expect(s.total, 0);
    expect(s.releases.single.tag, 'v0');
  });
}
