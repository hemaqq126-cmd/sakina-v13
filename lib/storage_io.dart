import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// This build can keep files on the device.
bool get canKeepFiles => true;

/// The path of a file already saved under [name], or null when there is none.
Future<String?> savedPath(String name) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final f = File('${dir.path}/$name');
    return await f.exists() ? f.path : null;
  } catch (_) {
    return null;
  }
}

/// Downloads [url] into the app's documents folder as [name] and returns its
/// path. [onProgress] gets (received, total) bytes, total 0 when unknown.
Future<String> fetchToDocuments(
  String name,
  String url, {
  void Function(int received, int total)? onProgress,
}) async {
  final dir = await getApplicationDocumentsDirectory();
  final target = File('${dir.path}/$name');
  final part = File('${target.path}.part');
  final client = http.Client();
  try {
    final res = await client
        .send(http.Request('GET', Uri.parse(url)))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw HttpException('status ${res.statusCode}');
    }
    final total = res.contentLength ?? 0;
    var received = 0;
    final sink = part.openWrite();
    await for (final chunk in res.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    await sink.close();
    if (await target.exists()) await target.delete();
    await part.rename(target.path);
    return target.path;
  } finally {
    client.close();
    if (await part.exists()) {
      try {
        await part.delete();
      } catch (_) {}
    }
  }
}

/// The SHA-256 of a file on disk as lowercase hex, or null when it cannot be
/// read. Used to check a downloaded update against the published checksum.
Future<String?> sha256OfFile(String path) async {
  try {
    final digest = await crypto.sha256.bind(File(path).openRead()).first;
    return digest.toString();
  } catch (_) {
    return null;
  }
}
