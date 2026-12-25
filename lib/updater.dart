import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'storage.dart';

/// One release of the app, as GitHub describes it.
class UpdateInfo {
  final String tag;
  final String title;
  final String notes;
  final String apkUrl;
  final int size;

  /// The published SHA-256 of [apkUrl], read from the release's SHA256SUMS
  /// asset. Null when the release does not publish one, in which case the
  /// download is accepted but the installer's own signature check is the only
  /// gate (as it always was).
  final String? sha256;
  const UpdateInfo({
    required this.tag,
    required this.title,
    required this.notes,
    required this.apkUrl,
    required this.size,
    this.sha256,
  });

  /// "v1.4.2" -> "1.4.2"
  String get versionLabel => tag.replaceFirst(RegExp('^[vV]'), '');
}

/// The in-app updater.
///
/// The comparison is on numbers, never on strings: the running build is known
/// from [currentVersion] and [currentBuild] (which are checked against
/// pubspec.yaml by a test), and the release tag is parsed into the same shape,
/// with or without its leading "v" and with or without a "+build" part.
///
/// Android's versionCode is `2000 + build` because Flutter adds that offset, so
/// the numbers here are kept in the same terms the installed APK reports.
class Updater {
  static const String repo = 'hemaqq126-cmd/sakina-v13';

  /// The release asset the site's button and this updater both point at. It has
  /// no version in its name on purpose, so the same address keeps working after
  /// every release.
  static const String apkAsset = 'tazkeer-arm64-v8a.apk';

  /// Where a browser sends someone who wants the app.
  static const String downloadUrl =
      'https://github.com/$repo/releases/latest/download/$apkAsset';

  /// Kept in step with pubspec.yaml by test/updater_test.dart.
  static const String currentVersion = '1.6.0';
  static const int currentBuild = 19;
  static const int versionCodeOffset = 2000;

  static int get currentVersionCode => versionCodeOffset + currentBuild;

  /// "v1.4.2+9" -> ([1, 4, 2], 9). Anything unparsable reads as zeros, which
  /// can never look newer than what is installed.
  static (List<int>, int?) parse(String tag) {
    var s = tag.trim();
    if (s.startsWith('v') || s.startsWith('V')) s = s.substring(1);
    int? build;
    final plus = s.indexOf('+');
    if (plus >= 0) {
      build = int.tryParse(s.substring(plus + 1).trim());
      s = s.substring(0, plus);
    }
    final parts = <int>[];
    for (final piece in s.split('.')) {
      final digits = RegExp(r'^\d+').firstMatch(piece.trim());
      parts.add(digits == null ? 0 : int.parse(digits.group(0)!));
    }
    while (parts.length < 3) {
      parts.add(0);
    }
    return (parts.sublist(0, 3), build);
  }

  /// -1 when [a] is older, 0 when they are the same release, 1 when newer.
  static int compare(String a, String b) {
    final (pa, ba) = parse(a);
    final (pb, bb) = parse(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i] > pb[i] ? 1 : -1;
    }
    final x = ba ?? 0;
    final y = bb ?? 0;
    if (x == y) return 0;
    return x > y ? 1 : -1;
  }

  /// Whether the release named by [tag] is worth offering to someone running
  /// [current] / [buildNumber]. A tag with no build number only counts as newer
  /// when its version part is newer.
  static bool isNewer(
    String tag, {
    String current = currentVersion,
    int buildNumber = currentBuild,
  }) {
    final (pv, pb) = parse(tag);
    final (cv, cb) = parse(current);
    for (var i = 0; i < 3; i++) {
      if (pv[i] != cv[i]) return pv[i] > cv[i];
    }
    if (pb == null) return false;
    final base = buildNumber > 0 ? buildNumber : (cb ?? 0);
    return pb > base;
  }

  static const Map<String, String> _headers = <String, String>{
    'Accept': 'application/vnd.github+json',
    'User-Agent': 'SAKINA-app',
  };

  /// The newest release, or null on any failure at all (offline, rate limit,
  /// no APK attached). Callers stay quiet when this returns null.
  static Future<UpdateInfo?> latest() async {
    final client = http.Client();
    try {
      final res = await client
          .get(Uri.parse('https://api.github.com/repos/$repo/releases/latest'),
              headers: _headers)
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      final tag = (body['tag_name'] as String?)?.trim();
      if (tag == null || tag.isEmpty) return null;
      final assets = (body['assets'] as List<dynamic>? ?? const <dynamic>[]);
      Map<String, dynamic>? sums;
      for (final a in assets) {
        final m = a as Map<String, dynamic>;
        if (m['name'] == 'SHA256SUMS') {
          sums = m;
          break;
        }
      }
      Map<String, dynamic>? apk;
      for (final a in assets) {
        final m = a as Map<String, dynamic>;
        if (m['name'] == apkAsset) {
          apk = m;
          break;
        }
      }
      // The assets were renamed tazkeer-* in 1.4.9; an older release, or a
      // future rename, still matches on the ABI suffix rather than on nothing.
      if (apk == null) {
        for (final a in assets) {
          final m = a as Map<String, dynamic>;
          final name = (m['name'] as String?) ?? '';
          if (name.endsWith('-arm64-v8a.apk')) {
            apk = m;
            break;
          }
        }
      }
      if (apk == null) return null;
      final url = apk['browser_download_url'] as String?;
      if (url == null || url.isEmpty) return null;
      final sumsUrl = sums?['browser_download_url'] as String?;
      final fileName = (apk['name'] as String?) ??
          Uri.parse(url).pathSegments.last;
      String? digest;
      if (sumsUrl != null && sumsUrl.isNotEmpty) {
        digest = await _publishedDigest(sumsUrl, fileName);
      }
      return UpdateInfo(
        tag: tag,
        title: (body['name'] as String?)?.trim().isNotEmpty == true
            ? (body['name'] as String).trim()
            : tag,
        notes: (body['body'] as String?)?.trim() ?? '',
        apkUrl: url,
        size: (apk['size'] as num?)?.toInt() ?? 0,
        sha256: digest,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Reads the SHA-256 for [fileName] out of a `sha256sum`-style file. Returns
  /// null on any problem: a missing sums file must not block an update, and a
  /// real mismatch is caught after the download.
  static Future<String?> _publishedDigest(String url, String fileName) async {
    final client = http.Client();
    try {
      final res = await client
          .get(Uri.parse(url), headers: <String, String>{'User-Agent': 'SAKINA-app'})
          .timeout(const Duration(seconds: 10));
      if (res.statusCode != 200) return null;
      for (final line in const LineSplitter().convert(res.body)) {
        final parts = line.trim().split(RegExp(r'\s+'));
        if (parts.length < 2) continue;
        var name = parts.last;
        if (name.startsWith('*')) name = name.substring(1);
        if (name == fileName && RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(parts.first)) {
          return parts.first.toLowerCase();
        }
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Downloads the APK and returns its path. Progress is 0..1, or -1 when the
  /// server does not say how big the file is. Android only; the browser never
  /// calls this (there is nothing to install from a tab).
  /// Downloads the APK, checks it against the published SHA-256 when there is
  /// one, and returns its path. Throws [StateError] on a mismatch, so a release
  /// asset that was swapped after publication never reaches the installer.
  static Future<String> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final path = await fetchToDocuments('sakina_update.apk', info.apkUrl,
        onProgress: (r, t) {
      final total = t > 0 ? t : info.size;
      if (total > 0) onProgress?.call((r / total).clamp(0.0, 1.0));
    });
    final expected = info.sha256;
    if (expected != null) {
      // Null in the browser build, where there is no downloaded file to hash.
      final actual = await sha256OfFile(path);
      if (actual != null && actual != expected) {
        throw StateError('checksum mismatch');
      }
    }
    return path;
  }
}
