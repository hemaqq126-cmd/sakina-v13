import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'storage.dart';

/// Recitation. The reciter is one constant, so changing him later is one line
/// and never touches the player.
///
/// Sources:
///  * per ayah: everyayah.com, the Minshawi murattal set (verified against real
///    files for 1:1, 2:255 and 114:6 before this was wired in)
///  * a whole surah for offline listening: mp3quran.net, the `minsh` set
class Recitation {
  static const String reciterId = 'minshawi';
  static const String reciterName = 'المنشاوي';
  static const String sourceCredit = 'everyayah.com · mp3quran.net';

  static const String _ayahBase =
      'https://everyayah.com/data/Minshawy_Murattal_128kbps';
  static const String _surahBase = 'https://server8.mp3quran.net/minsh';

  static String ayahUrl(int surah, int ayah) =>
      '$_ayahBase/${_p(surah)}${_p(ayah)}.mp3';

  static String surahUrl(int surah) => '$_surahBase/${_p(surah)}.mp3';

  static String _p(int n) => n.toString().padLeft(3, '0');
}

/// One surah kept on the phone, so it plays with no connection. In the browser
/// nothing is kept: [download] hands back the stream address instead, and
/// [canKeepFiles] is false so the UI can say so.
class SurahDownloads {
  static String _name(int surah) => 'surah_${Recitation._p(surah)}.mp3';

  static Future<String?> cached(int surah) => savedPath(_name(surah));

  static Future<String> download(
    int surah, {
    void Function(int received, int total)? onProgress,
  }) =>
      fetchToDocuments(_name(surah), Recitation.surahUrl(surah),
          onProgress: onProgress);
}

/// A small player for one ayah at a time. Every failure is caught: with no
/// connection the app says so in one line and stays where it was.
class AyahPlayer extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<void>? _doneSub;
  StreamSubscription<Duration>? _posSub;

  String? ref; // "surah:ayah"
  int? surah, ayah;
  bool loading = false;
  bool playing = false;
  String? error;
  Duration position = Duration.zero;
  Duration duration = Duration.zero;

  AyahPlayer() {
    _doneSub = _player.onPlayerComplete.listen((_) {
      playing = false;
      position = Duration.zero;
      notifyListeners();
    });
    _posSub = _player.onPositionChanged.listen((d) {
      position = d;
      notifyListeners();
    });
  }

  Future<void> play(int s, int a) async {
    error = null;
    loading = true;
    playing = false;
    surah = s;
    ayah = a;
    ref = '$s:$a';
    notifyListeners();
    try {
      await _player.stop();
      await _player.play(UrlSource(Recitation.ayahUrl(s, a)));
      playing = true;
    } catch (_) {
      error = 'التلاوة محتاجة نت';
      playing = false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// Plays a surah from wherever [src] points: a file saved on the phone, or a
  /// stream address in the browser.
  Future<void> playSource(String src, {int? surahNumber}) async {
    error = null;
    loading = true;
    notifyListeners();
    try {
      await _player.stop();
      final remote = src.startsWith('http');
      await _player.play(
          remote ? UrlSource(src) : DeviceFileSource(src));
      playing = true;
      surah = surahNumber;
      ayah = null;
      ref = surahNumber == null ? null : 'سورة $surahNumber';
    } catch (_) {
      error = 'مش قادر أشغّل الملف';
      playing = false;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> pause() async {
    try {
      await _player.pause();
    } catch (_) {}
    playing = false;
    notifyListeners();
  }

  Future<void> resume() async {
    try {
      await _player.resume();
      playing = true;
    } catch (_) {}
    notifyListeners();
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
    playing = false;
    loading = false;
    ref = null;
    surah = null;
    ayah = null;
    position = Duration.zero;
    notifyListeners();
  }

  @override
  void dispose() {
    _doneSub?.cancel();
    _posSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
