/// File storage, split by platform.
///
/// The phone build keeps files on the device (the surah mp3s, the downloaded
/// APK). The browser build has no such store, so it streams instead. Everything
/// that needs a file goes through this one door, so nothing else in the app has
/// to import `dart:io` and the web build still compiles.
export 'storage_web.dart' if (dart.library.io) 'storage_io.dart';
