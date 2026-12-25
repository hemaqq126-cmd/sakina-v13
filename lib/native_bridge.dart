import 'package:flutter/services.dart';

/// Bridge to the Android side: location, exact alarms and adhan playback.
/// Every call is guarded, so the app still runs (without adhan) when the
/// platform side is missing, e.g. in tests.
class NativeBridge {
  static const MethodChannel _ch = MethodChannel('sakina/native');

  /// Returns "lat,lng" for the device, or null when location is unavailable
  /// or permission was refused.
  static Future<String?> locate() async {
    try {
      final r = await _ch.invokeMethod<String>('locate');
      return r;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> exactAlarmGranted() async {
    try {
      return await _ch.invokeMethod<bool>('exactAlarmGranted') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openExactAlarmSettings() async {
    try {
      await _ch.invokeMethod<void>('openExactAlarmSettings');
    } catch (_) {}
  }

  static Future<void> requestNotificationPermission() async {
    try {
      await _ch.invokeMethod<void>('requestNotification');
    } catch (_) {}
  }

  /// Schedules the adhan. [millis] are epoch milliseconds, [labels] the prayer
  /// names, index for index.
  static Future<void> scheduleAdhan(List<int> millis, List<String> labels,
      {List<String> lines = const <String>[],
      List<String> notes = const <String>[]}) async {
    try {
      await _ch.invokeMethod<void>('scheduleAdhan', <String, dynamic>{
        'at': millis,
        'labels': labels,
        'lines': lines,
        'notes': notes,
      });
    } catch (_) {}
  }

  static Future<void> cancelAdhan() async {
    try {
      await _ch.invokeMethod<void>('cancelAdhan');
    } catch (_) {}
  }

  static Future<void> playAdhanNow() async {
    try {
      await _ch.invokeMethod<void>('playAdhanNow');
    } catch (_) {}
  }

  /// A short wooden bead click, synthesised in the app (no licence, no file
  /// from the internet). One per tap.
  static Future<void> tapSound() async {
    try {
      await _ch.invokeMethod<void>('tapSound');
    } catch (_) {}
  }

  /// Pushes the next prayer and today's count to the home-screen widget, and
  /// the verse the widget card carries — the same words the app reads from the
  /// bundled file, so the card still draws if the widget cannot read it.
  static Future<void> updateWidget(String prayer, String time, String count,
      {String? ayah, String? ayahRef}) async {
    try {
      await _ch.invokeMethod<void>('updateWidget', <String, dynamic>{
        'prayer': prayer,
        'time': time,
        'count': count,
        'ayah': ayah,
        'ayahRef': ayahRef,
      });
    } catch (_) {}
  }

  static Future<void> stopAdhan() async {
    try {
      await _ch.invokeMethod<void>('stopAdhan');
    } catch (_) {}
  }

  /// Whether Android lets this app hand an APK to its installer yet. The first
  /// time it does not, the app says one plain line and opens the setting.
  /// SHA-256 (lowercase hex) of the certificate this copy of the app is signed
  /// with, or null when the platform side cannot say.
  static Future<String?> appSignerSha256() async {
    try {
      return await _ch.invokeMethod<String>('appSignerSha256');
    } catch (_) {
      return null;
    }
  }

  /// SHA-256 (lowercase hex) of the certificate the APK at [path] is signed
  /// with, read without installing it. Null when it cannot be read.
  static Future<String?> apkSignerSha256(String path) async {
    try {
      return await _ch.invokeMethod<String>('apkSignerSha256', <String, dynamic>{
        'path': path,
      });
    } catch (_) {
      return null;
    }
  }

  static Future<bool> canInstallPackages() async {
    try {
      return await _ch.invokeMethod<bool>('canInstallPackages') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openInstallSettings() async {
    try {
      await _ch.invokeMethod<void>('openInstallSettings');
    } catch (_) {}
  }

  /// Hands the downloaded APK to the system installer. False means it did not
  /// open (usually the permission above).
  static Future<bool> installApk(String path) async {
    try {
      return await _ch.invokeMethod<bool>('installApk', <String, dynamic>{
            'path': path,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// The ayah the home-screen widget was tapped on, as "surah:ayah", once.
  static Future<String?> takeWidgetAyah() async {
    try {
      return await _ch.invokeMethod<String>('takeWidgetAyah');
    } catch (_) {
      return null;
    }
  }
}
