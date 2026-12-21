import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// One release of the app, as GitHub describes it.
class UpdateInfo {
  final String tag;
  final String title;
  final String notes;
  final String apkUrl;
  final int size;
  const UpdateInfo({
    required this.tag,
    required this.title,
    required this.notes,
    required this.apkUrl,
    required this.size,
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
  static const String apkAsset = 'sakina-arm64-v8a.apk';

  /// Kept in step with pubspec.yaml by test/updater_test.dart.
  static const String currentVersion = '1.4.8';
  static const int currentBuild = 14;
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
      Map<String, dynamic>? apk;
      for (final a in assets) {
        final m = a as Map<String, dynamic>;
        if (m['name'] == apkAsset) {
          apk = m;
          break;
        }
      }
      if (apk == null) return null;
      final url = apk['browser_download_url'] as String?;
      if (url == null || url.isEmpty) return null;
      return UpdateInfo(
        tag: tag,
        title: (body['name'] as String?)?.trim().isNotEmpty == true
            ? (body['name'] as String).trim()
            : tag,
        notes: (body['body'] as String?)?.trim() ?? '',
        apkUrl: url,
        size: (apk['size'] as num?)?.toInt() ?? 0,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Downloads the APK to the app's cache. Progress is 0..1, or -1 when the
  /// server does not say how big the file is.
  static Future<File> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await getTemporaryDirectory();
    final target = File('${dir.path}/sakina_update.apk');
    final part = File('${target.path}.part');
    final client = http.Client();
    try {
      final res = await client
          .send(http.Request('GET', Uri.parse(info.apkUrl)))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) {
        throw HttpException('status ${res.statusCode}');
      }
      final total = res.contentLength ?? info.size;
      var received = 0;
      final sink = part.openWrite();
      await for (final chunk in res.stream) {
        sink.add(chunk);
        received += chunk.length;
        if (total > 0) onProgress?.call((received / total).clamp(0.0, 1.0));
      }
      await sink.close();
      if (await target.exists()) await target.delete();
      await part.rename(target.path);
      return target;
    } finally {
      client.close();
      if (await part.exists()) {
        try {
          await part.delete();
        } catch (_) {}
      }
    }
  }
}
