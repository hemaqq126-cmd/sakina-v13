import 'package:url_launcher/url_launcher.dart';

/// Opens a link outside the app: a new tab in the browser, the browser on the
/// phone. Failure is silent; the caller never blocks on it.
Future<bool> openExternal(String url) async {
  try {
    return await launchUrl(Uri.parse(url),
        mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
