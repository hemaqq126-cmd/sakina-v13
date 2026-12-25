/// The browser has no file store we can promise, so nothing is kept: a
/// download is just the address the player streams from.
bool get canKeepFiles => false;

Future<String?> savedPath(String name) async => null;

/// There is no file to write, so this hands back [url] itself, which the
/// players accept as a stream. Progress is reported once, complete.
Future<String> fetchToDocuments(
  String name,
  String url, {
  void Function(int received, int total)? onProgress,
}) async {
  onProgress?.call(1, 1);
  return url;
}

/// Nothing is kept in the browser, so there is no file to hash.
Future<String?> sha256OfFile(String path) async => null;
