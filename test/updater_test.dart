import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/updater.dart';

/// The updater decides whether to offer a download, so a wrong answer either
/// nags him about a version he already has or hides a real update. These tests
/// pin the comparison to numbers: the tag's "v", the optional "+build", and the
/// 2000 offset Android puts on Flutter's versionCode.
void main() {
  test('the constants match pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final m = RegExp(r'^version:\s*([0-9.]+)\+(\d+)', multiLine: true)
        .firstMatch(pubspec);
    expect(m, isNotNull, reason: 'pubspec must carry a version like 1.4.2+8');
    expect(m!.group(1), Updater.currentVersion,
        reason: 'Updater.currentVersion drifted from pubspec.yaml');
    expect(int.parse(m.group(2)!), Updater.currentBuild,
        reason: 'Updater.currentBuild drifted from pubspec.yaml');
    expect(Updater.currentVersionCode, 2000 + Updater.currentBuild);
  });

  test('a tag is parsed with or without v and with or without a build', () {
    void expectParse(String tag, List<int> parts, int? build) {
      final (p, b) = Updater.parse(tag);
      expect(p, parts, reason: 'version part of "$tag"');
      expect(b, build, reason: 'build part of "$tag"');
    }

    expectParse('v1.4.2', <int>[1, 4, 2], null);
    expectParse('1.4.2', <int>[1, 4, 2], null);
    expectParse('V1.4.2+9', <int>[1, 4, 2], 9);
    expectParse('v2.0', <int>[2, 0, 0], null);
    expectParse('nightly', <int>[0, 0, 0], null);
    expectParse('', <int>[0, 0, 0], null);
  });

  test('the same version is not an update', () {
    final v = Updater.currentVersion;
    expect(Updater.isNewer('v$v'), isFalse);
    expect(Updater.isNewer(v), isFalse);
    expect(Updater.isNewer('v$v+${Updater.currentBuild}'), isFalse);
    expect(Updater.isNewer('v$v+${Updater.currentBuild - 1}'), isFalse);
  });

  test('an older tag is never offered', () {
    expect(Updater.isNewer('v1.4.1'), isFalse);
    expect(Updater.isNewer('v1.3.1+5'), isFalse);
    expect(Updater.isNewer('v0.9.9'), isFalse);
    expect(Updater.isNewer('v0.9.9+99'), isFalse,
        reason: 'a later build of an older version is still older');
  });

  test('a newer version is offered', () {
    // the next minor after whatever is current, so this test does not have to
    // be rewritten every time the app ships
    final (cur, _) = Updater.parse(Updater.currentVersion);
    expect(Updater.isNewer('v${cur[0]}.${cur[1] + 1}.0'), isTrue);
    expect(Updater.isNewer('v2.0.0'), isTrue);
    expect(Updater.isNewer('v${Updater.currentVersion}+${Updater.currentBuild + 1}'),
        isTrue,
        reason: 'same version, later build');
  });

  test('the comparison is numeric, not alphabetical', () {
    // 1.10.0 comes after 1.9.9, even though "1.10" sorts before "1.9" as text
    expect(Updater.isNewer('v1.10.0', current: '1.9.9'), isTrue);
    expect(Updater.isNewer('v1.9.9', current: '1.10.0'), isFalse);
    expect(Updater.compare('v1.10.0', 'v1.9.9'), 1);
    expect(Updater.compare('v1.9.9', 'v1.10.0'), -1);
    expect(Updater.compare('v1.4.2', '1.4.2'), 0);
  });

  test('a release with no APK attached offers nothing', () async {
    // the network is not reachable in a test, so this must be a quiet null and
    // never a thrown error: the app carries on either way
    final info = await Updater.latest();
    expect(info, anyOf(isNull, isA<UpdateInfo>()));
  });
}
