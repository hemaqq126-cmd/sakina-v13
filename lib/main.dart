import 'dart:ui' show FontFeature;
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_data.dart' show morningAdhkar;
import 'adhkar_page.dart';
import 'ayat_data.dart';
import 'cities.dart';
import 'khatma.dart';
import 'daily.dart';
import 'more_pages.dart';
import 'mushaf.dart';
import 'mushaf_pages.dart';
import 'pagination.dart';
import 'native_bridge.dart';
import 'open_url.dart';
import 'prayer_home.dart';
import 'prayer_times.dart';
import 'quran.dart';
import 'share.dart';
import 'updater.dart';

// «ذكر» wears the v1.4.4 look he asked to go back to: dark emerald surfaces,
// gold as the structural accent.
const ink = Color(0xFF07130F);
const deep = Color(0xFF0D211A);
const emerald = Color(0xFF174333);
const gold = Color(0xFFD2B477);
const ivory = Color(0xFFF1E8D5);
const muted = Color(0xFFAFB9AE);
// translucent fills that used to be written inline, kept as named colours
const hairline = Color(0x1FD2B477); // gold at 12%
const paperAlt = Color(0x08FFFFFF); // white at 3%

void main() => runApp(const SakinaApp());

class SakinaApp extends StatelessWidget {
  const SakinaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'تذكير',
        builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink()),
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: ink,
          colorScheme: const ColorScheme.dark(
              primary: gold, secondary: emerald, surface: deep),
          dialogTheme: const DialogThemeData(
              backgroundColor: deep, surfaceTintColor: Colors.transparent),
          bottomSheetTheme: const BottomSheetThemeData(
              backgroundColor: deep, surfaceTintColor: Colors.transparent),
          dividerColor: hairline,
          useMaterial3: true,
          fontFamily: 'sans-serif',
        ),
        home: const SplashThen(SakinaShell.new),
      );
}

/// The reminder under the adhan notification, taken word for word from the
/// bundled adhkar data: the hadith about sitting in dhikr after the prayer,
/// with the reference the data gives it. Nothing here is written by hand, and
/// if the bundle ever loses that entry the line simply goes away.
String adhanReminder() {
  const src = '';
  for (final item in morningAdhkar) {
    if (item.source.contains('لأن أقعد مع قوم يذكرون')) {
      final open = item.source.indexOf('((');
      final close = item.source.indexOf(')).');
      if (open >= 0 && close > open) {
        final hadith = item.source.substring(open + 2, close).trim();
        final tail = item.source.substring(close + 3).trim();
        final ref =
            tail.split('،').take(2).join('،').replaceAll('.', '').trim();
        return '$hadith — $ref';
      }
    }
  }
  return src;
}

class Dhikr {
  final String title, subtitle, source;
  final int suggestedGoal;
  const Dhikr(this.title, this.subtitle, this.source, this.suggestedGoal);
}

const dhikrItems = <Dhikr>[
  Dhikr('سُبْحَانَ اللَّهِ', 'تنزيه الله تعالى عن كل نقص', 'ذكر مطلق', 33),
  Dhikr('الْحَمْدُ لِلَّهِ', 'الثناء على الله وحمده', 'ذكر مطلق', 33),
  Dhikr('اللَّهُ أَكْبَرُ', 'الله أكبر من كل شيء', 'ذكر مطلق', 34),
  Dhikr('أَسْتَغْفِرُ اللَّهَ', 'طلب المغفرة من الله',
      'صحيح مسلم: كان النبي ﷺ يستغفر الله ويتوب إليه في اليوم مائة مرة', 100),
  Dhikr('لَا إِلَهَ إِلَّا اللَّهُ', 'إفراد الله بالعبادة', 'ذكر مطلق', 100),
  Dhikr('لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ',
      'تفويض الأمر والاستعانة بالله', 'متفق عليه: كنز من كنوز الجنة', 100),
];

/// The launch screen: dark emerald, the gold wordmark and the one line, then
/// the app. It lives inside the running app, so returning from the background
/// never replays it; only a cold start does.
class SplashThen extends StatefulWidget {
  final Widget Function() build;
  const SplashThen(this.build, {super.key});
  @override
  State<SplashThen> createState() => _SplashThenState();
}

class _SplashThenState extends State<SplashThen> {
  bool _done = false;
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _done = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      child: _done ? widget.build() : const _Splash(),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return Material(
      color: deep,
      child: const SizedBox.expand(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('تذكير',
                  style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 92,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: gold)),
              SizedBox(height: 14),
              Text('تسبيح وأذكار ومصحف كامل',
                  style: TextStyle(
                      fontFamily: 'Amiri', fontSize: 20, color: ivory)),
              SizedBox(height: 6),
              Text('من غير نت ومن غير إعلانات',
                  style: TextStyle(
                      fontFamily: 'Amiri', fontSize: 15, color: muted)),
            ],
          ),
        ),
      ),
    );
  }
}

class SakinaShell extends StatefulWidget {
  const SakinaShell({super.key});
  @override
  State<SakinaShell> createState() => _SakinaShellState();
}

class _SakinaShellState extends State<SakinaShell>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  int tab = 0, count = 0, total = 0, today = 0, goal = 33, selectedDhikr = 0;
  bool roundFlash = false;
  Timer? _flashTimer;
  bool _updateShown = false;
  bool _updateChecking = false;
  Timer? _updateTimer;
  QuranText? quran;
  Ayah? dailyAyah;
  DateTime khatmaStart = DateTime.now();
  int khatmaLastPage = 0;
  final ValueNotifier<int?> mushafJump = ValueNotifier<int?>(null);
  Map<String, int> days = <String, int>{};
  Map<String, int> adhkarDone = <String, int>{};
  String adhkarDay = '';
  bool haptics = true;
  bool sound = true;
  bool adhanOn = true;
  bool fromGps = true;
  bool exactGranted = false;
  City place = egyptCities[3];

  /// The last fix the phone gave, used for the adhan times so the alarms follow
  /// the real place rather than the picked city.
  double? gpsLat, gpsLng;
  late PrayerTimes times = _computeFor(place, DateTime.now());

  late final AnimationController ambience =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))
        ..repeat();
  late final AnimationController pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
      lowerBound: .96,
      upperBound: 1)
    ..repeat(reverse: true);

  /// The day's times at the phone's own coordinates when it has a fix, else at
  /// the picked city.
  PrayerTimes _forDay(DateTime day) => (fromGps &&
          gpsLat != null &&
          gpsLng != null)
      ? PrayerTimes.compute(latitude: gpsLat!, longitude: gpsLng!, date: day)
      : _computeFor(place, day);

  static PrayerTimes _computeFor(City c, DateTime day) =>
      PrayerTimes.compute(latitude: c.lat, longitude: c.lng, date: day);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    // one quiet look for a newer build, well after the first frame, so the app
    // is never held up by it and says nothing when it cannot reach GitHub
    _updateTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) _checkUpdate();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkWidgetAyah());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateTimer?.cancel();
    _flashTimer?.cancel();
    mushafJump.dispose();
    ambience.dispose();
    pulse.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPrayerState();
      _checkWidgetAyah();
    } else if (state == AppLifecycleState.paused) {
      _pushWidget();
    }
  }

  /// The day key every counter is filed under. It must be the same shape
  /// [Daily.key] produces, or the stats screen looks up a day that is never
  /// there and shows zeros.
  String get _todayKey => Daily.key(DateTime.now());

  /// The key older builds wrote. Read only, to carry a count across the fix.
  String get _legacyTodayKey {
    final d = DateTime.now();
    return 'today_${d.year}_${d.month}_${d.day}';
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final mushaf = await QuranText.load();
    final savedDay = p.getString('day_key');
    final savedCity = p.getInt('city_index') ?? 3;
    if (!mounted) return;
    setState(() {
      quran = mushaf;
      dailyAyah = mushaf.at(
          dailyRefs[Daily.ayahIndexFor(DateTime.now(), dailyRefs.length)].$1,
          dailyRefs[Daily.ayahIndexFor(DateTime.now(), dailyRefs.length)].$2);
      count = p.getInt('count') ?? 0;
      total = p.getInt('total') ?? 0;
      goal = p.getInt('goal') ?? 33;
      selectedDhikr =
          (p.getInt('dhikr') ?? 0).clamp(0, dhikrItems.length - 1).toInt();
      haptics = p.getBool('haptics') ?? true;
      sound = p.getBool('sound') ?? true;
      adhanOn = p.getBool('adhan_on') ?? true;
      fromGps = p.getBool('use_gps') ?? true;
      place = egyptCities[savedCity.clamp(0, egyptCities.length - 1).toInt()];
      days = decodeDays(p.getString('days_json'));
      if (savedDay == _legacyTodayKey && (days[_todayKey] ?? 0) == 0) {
        final carried = p.getInt(_legacyTodayKey) ?? 0;
        if (carried > 0) days[_todayKey] = carried;
      }
      today = days[_todayKey] ?? 0;
      final ks = p.getString('khatma_start');
      khatmaStart = ks == null
          ? DateTime.now()
          : (DateTime.tryParse(ks) ?? DateTime.now());
      khatmaLastPage =
          (p.getInt('khatma_last_page') ?? 0).clamp(0, Khatma.totalPages);
      adhkarDay = p.getString('adhkar_day') ?? '';
      adhkarDone = adhkarDay == _todayKey
          ? decodeDays(p.getString('adhkar_json'))
          : <String, int>{};
      times = _computeFor(place, DateTime.now());
    });
    await _refreshPrayerState();
    if (fromGps) await _locateQuietly();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt('count', count);
    await p.setInt('total', total);
    await p.setInt('goal', goal);
    await p.setInt('dhikr', selectedDhikr);
    await p.setBool('haptics', haptics);
    await p.setBool('sound', sound);
    await p.setBool('adhan_on', adhanOn);
    await p.setBool('use_gps', fromGps);
    await p.setInt('city_index', egyptCities.indexOf(place));
    await p.setString('day_key', _todayKey);
    await p.setInt(_todayKey, today);
    await p.setString('days_json', encodeDays(days));
    await p.setString('khatma_start', khatmaStart.toIso8601String());
    await p.setInt('khatma_last_page', khatmaLastPage);
    await p.setString('adhkar_day', _todayKey);
    await p.setString('adhkar_json', encodeDays(adhkarDone));
  }

  Future<void> _refreshPrayerState() async {
    final granted = await NativeBridge.exactAlarmGranted();
    if (!mounted) return;
    setState(() {
      exactGranted = granted;
      times = _computeFor(place, DateTime.now());
    });
    await _scheduleAdhan();
    _pushWidget();
  }

  void _pushWidget() {
    final next = times.nextAfter(DateTime.now());
    final q = quran;
    // the verse on the widget card, read from the same bundled file the mushaf
    // uses, and handed over as a copy so the card never depends on one read
    NativeBridge.updateWidget(
      next.name,
      next.clock,
      '$today',
      ayah: q?.raw(87, 14),
      ayahRef: q == null ? null : 'سورة ${q.surah(87).name} · آية ١٤',
    );
  }

  /// Asks the phone where it is; falls back silently to the chosen city.
  Future<void> _locateQuietly() async {
    final fix = await NativeBridge.locate();
    if (fix == null || !mounted) return;
    final parts = fix.split(',');
    if (parts.length != 2) return;
    final lat = double.tryParse(parts[0]);
    final lng = double.tryParse(parts[1]);
    if (lat == null || lng == null) return;
    setState(() {
      gpsLat = lat;
      gpsLng = lng;
      times = PrayerTimes.compute(
          latitude: lat, longitude: lng, date: DateTime.now());
      fromGps = true;
    });
    await _save();
    await _scheduleAdhan();
  }

  Future<void> _locateFromButton() async {
    final fix = await NativeBridge.locate();
    if (!mounted) return;
    if (fix == null) {
      _snack('مش قادر أوصل للموقع. اختار مدينتك من القايمة.');
      return;
    }
    final parts = fix.split(',');
    final lat = double.tryParse(parts[0]);
    final lng = double.tryParse(parts[1]);
    if (lat == null || lng == null) return;
    setState(() {
      gpsLat = lat;
      gpsLng = lng;
      times = PrayerTimes.compute(
          latitude: lat, longitude: lng, date: DateTime.now());
      fromGps = true;
    });
    await _save();
    await _scheduleAdhan();
    _snack('ظبطت المواقيت على موقعك الحالي.');
  }

  /// Schedules the next ten days of adhan with Android, so it fires with the
  /// screen off and keeps firing if the app is not opened for a while.
  Future<void> _scheduleAdhan() async {
    if (!adhanOn) {
      await NativeBridge.cancelAdhan();
      return;
    }
    final now = DateTime.now();
    final at = <int>[];
    final labels = <String>[];
    final lines = <String>[];
    final notes = <String>[];
    final reminder = adhanReminder();
    for (var d = 0; d < 10; d++) {
      final day = DateTime(now.year, now.month, now.day).add(Duration(days: d));
      final t = _forDay(day);
      for (final entry in t.day) {
        if (entry.time.isAfter(now.add(const Duration(seconds: 20)))) {
          at.add(entry.time.millisecondsSinceEpoch);
          labels.add(entry.name);
          lines.add('${entry.name} ${entry.clock}');
          notes.add(reminder);
        }
      }
    }
    await NativeBridge.scheduleAdhan(at, labels, lines: lines, notes: notes);
  }

  // ------------------------------------------------------------- updater
  /// Asks GitHub whether a newer build exists. Silent unless there is one and
  /// he asks for it: no errors, no dialogs, never blocks the app.
  Future<void> _checkUpdate({bool manual = false}) async {
    // In a browser there is nothing to install: the manual check goes straight
    // to the APK, and the automatic one does nothing at all.
    if (kIsWeb) {
      if (manual) await openExternal(Updater.downloadUrl);
      return;
    }
    if (_updateChecking) return;
    _updateChecking = true;
    final info = await Updater.latest();
    _updateChecking = false;
    if (!mounted) return;
    if (info == null) {
      if (manual) _snack('مش قادر أوصل. جرّب تاني لما يكون فيه نت.');
      return;
    }
    if (!Updater.isNewer(info.tag)) {
      if (manual) _snack('إنت على أحدث نسخة.');
      return;
    }
    if (!manual && _updateShown) return;
    _updateShown = true;
    await _offerUpdate(info);
  }

  String _firstLine(String notes) {
    for (final line in notes.split('\n')) {
      final t = line.replaceAll(RegExp(r'^[#*\-\s]+'), '').trim();
      if (t.isNotEmpty) return t;
    }
    return 'نسخة أحدث من تذكير.';
  }

  Future<void> _offerUpdate(UpdateInfo info) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: deep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('فيه تحديث ${info.versionLabel}',
            textAlign: TextAlign.right,
            style: const TextStyle(color: gold, fontSize: 18)),
        content: Text(_firstLine(info.notes),
            textAlign: TextAlign.right,
            style: const TextStyle(color: ivory, fontSize: 14, height: 1.7)),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('بعدين', style: TextStyle(color: muted))),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              style: FilledButton.styleFrom(
                  backgroundColor: gold, foregroundColor: ink),
              child: const Text('حدّث')),
        ],
      ),
    );
    if (go == true) await _runUpdate(info);
  }

  Future<void> _runUpdate(UpdateInfo info) async {
    final progress = ValueNotifier<double>(0);
    var closed = false;
    void closeBar() {
      if (closed) return;
      closed = true;
      Navigator.of(context, rootNavigator: true).pop();
    }

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (c) => AlertDialog(
        backgroundColor: deep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('بنزّل التحديث',
            textAlign: TextAlign.right,
            style: TextStyle(color: gold, fontSize: 17)),
        content: ValueListenableBuilder<double>(
          valueListenable: progress,
          builder: (_, v, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: v <= 0 ? null : v,
                  minHeight: 6,
                  backgroundColor: hairline,
                  valueColor: const AlwaysStoppedAnimation<Color>(gold),
                ),
              ),
              const SizedBox(height: 10),
              Text(v <= 0 ? 'بس لحظة…' : '${(v * 100).round()}%',
                  style: const TextStyle(color: muted, fontSize: 12)),
            ],
          ),
        ),
      ),
    );

    try {
      final path =
          await Updater.download(info, onProgress: (v) => progress.value = v);
      if (!mounted) return;
      closeBar();
      // Android refuses an update signed with a different certificate. Check
      // before handing the file to the installer, so a release built on a new
      // key says what to do instead of failing with the system's error.
      final mine = await NativeBridge.appSignerSha256();
      final theirs = await NativeBridge.apkSignerSha256(path);
      if (mine != null && theirs != null && mine != theirs) {
        if (mounted) await _showKeyChangeNotice();
        return;
      }
      final allowed = await NativeBridge.canInstallPackages();
      if (!allowed) {
        _snack('محتاج تسمح لتذكير إنها تنصّب تحديثات، هفتحلك الإعدادات.');
        await NativeBridge.openInstallSettings();
        return;
      }
      final ok = await NativeBridge.installApk(path);
      if (!ok && mounted) {
        _snack('مش قادر أفتح شاشة التنصيب.');
      }
    } on StateError {
      if (!mounted) return;
      closeBar();
      _snack('الملف اللي نزل مش مطابق للبصمة المنشورة، فمش هنصّبه.');
    } catch (_) {
      if (!mounted) return;
      closeBar();
      _snack('التنزيل ما كمّلش. جرّب تاني.');
    }
  }

  /// The release on offer is signed with a new key, so it cannot be installed
  /// over this copy. Say it plainly and send them to the download page.
  Future<void> _showKeyChangeNotice() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: deep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('التحديث ده محتاج تنصيب من جديد',
            textAlign: TextAlign.right,
            style: TextStyle(color: gold, fontSize: 17)),
        content: const Text(
            'النسخة الجديدة موقّعة بمفتاح جديد، وأندرويد مش بيقبل ينصّبها فوق '
            'النسخة اللي عندك. عشان تنصّبها: شيل «تذكير» من إعدادات الموبايل، '
            'وبعدين نزّلها ونصّبها من جديد من صفحة التنزيل.\n\n'
            'اللي جوه التطبيق (الورد، التقدّم، الملاحظات) هيتصفّر مع الحذف. '
            'المصحف والأذكار جوّه التطبيق نفسه، مش هيتأثروا.',
            textAlign: TextAlign.right,
            style: TextStyle(color: ivory, fontSize: 13.5, height: 1.8)),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('بعدين', style: TextStyle(color: muted))),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              style: FilledButton.styleFrom(
                  backgroundColor: gold, foregroundColor: ink),
              child: const Text('صفحة التنزيل')),
        ],
      ),
    );
    if (go == true) await openExternal(Updater.downloadUrl);
  }

  /// If the home-screen ayah widget was tapped, open the mushaf on that ayah.
  Future<void> _checkWidgetAyah() async {
    final ref = await NativeBridge.takeWidgetAyah();
    if (ref == null || !mounted) return;
    final parts = ref.split(':');
    if (parts.length != 2) return;
    final s = int.tryParse(parts[0]);
    final a = int.tryParse(parts[1]);
    if (s == null || a == null) return;
    _openMushafAt(pageOfAyah(s, a));
  }

  void _openMushafAt(int page) {
    setState(() => tab = 3);
    mushafJump.value = page;
  }

  Future<void> _newKhatma() async {
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: deep,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('ختمة جديدة',
            textAlign: TextAlign.right,
            style: TextStyle(color: gold, fontSize: 18)),
        content: const Text(
            'هيبدأ العدّ من النهاردة، و٦٠٤ صفحة على ٣٠ يوم. اللي قرأته قبل كده مش هيتحسب.',
            textAlign: TextAlign.right,
            style: TextStyle(color: ivory, fontSize: 14, height: 1.7)),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.of(c).pop(false),
              child: const Text('بعدين', style: TextStyle(color: muted))),
          FilledButton(
              onPressed: () => Navigator.of(c).pop(true),
              style: FilledButton.styleFrom(
                  backgroundColor: gold, foregroundColor: paperAlt),
              child: const Text('ابدأ')),
        ],
      ),
    );
    if (go != true || !mounted) return;
    setState(() {
      khatmaStart = DateTime.now();
      khatmaLastPage = 0;
    });
    await _save();
    if (mounted) _snack('ختمة جديدة، من النهاردة.');
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(text, style: const TextStyle(color: ivory)),
        backgroundColor: deep,
        behavior: SnackBarBehavior.floating,
      ));
  }

  /// One tap, one bead. The ring holds 33 beads; when the thirty-third lights,
  /// the whole round glows for a beat and then clears for a new one. The big
  /// number is the total and keeps climbing across rounds.
  void _tapDhikr() {
    setState(() {
      count++;
      total++;
      today++;
      days[_todayKey] = (days[_todayKey] ?? 0) + 1;
      if (count % 33 == 0) roundFlash = true;
    });
    if (count % 33 == 0) {
      _flashTimer?.cancel();
      _flashTimer = Timer(const Duration(milliseconds: 750), () {
        if (mounted) setState(() => roundFlash = false);
      });
    }
    if (haptics) HapticFeedback.selectionClick();
    if (sound) NativeBridge.tapSound();
    _save();
  }

  void _countAdhkar(String key, int done, int target) {
    if (done >= target) return;
    setState(() => adhkarDone[key] = done + 1);
    if (haptics) HapticFeedback.selectionClick();
    if (sound) NativeBridge.tapSound();
    _save();
  }

  void _resetAdhkar() {
    setState(() => adhkarDone = <String, int>{});
    _save();
  }

  void _reset() {
    setState(() => count = 0);
    _save();
  }

  void _chooseDhikr(int i) {
    setState(() {
      selectedDhikr = i;
      goal = dhikrItems[i].suggestedGoal;
      count = 0;
    });
    _save();
  }

  Future<void> _pickPlace() async {
    final picked = await showModalBottomSheet<Object>(
      context: context,
      backgroundColor: deep,
      builder: (ctx) => SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18, 8),
              child: Text('اختار مدينتك',
                  style: TextStyle(
                      color: ivory, fontSize: 20, fontWeight: FontWeight.bold)),
            ),
            TextButton.icon(
              onPressed: () => Navigator.pop(ctx, 'gps'),
              icon: const Icon(Icons.my_location, size: 18, color: gold),
              label: const Text('استخدم موقعي الحالي',
                  style: TextStyle(color: gold)),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: egyptCities.length,
                itemBuilder: (c, i) {
                  final city = egyptCities[i];
                  return ListTile(
                    title: Text(city.name,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: ivory, fontSize: 17)),
                    trailing: !fromGps && city.name == place.name
                        ? const Icon(Icons.check, color: gold, size: 18)
                        : null,
                    onTap: () => Navigator.pop(ctx, city),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (picked is String) {
      await _locateFromButton();
      return;
    }
    if (picked is City) {
      setState(() {
        place = picked;
        fromGps = false;
        times = _computeFor(place, DateTime.now());
      });
      await _save();
      await _scheduleAdhan();
    }
  }

  Future<void> _toggleAdhan(bool v) async {
    setState(() => adhanOn = v);
    await _save();
    if (v) {
      await NativeBridge.requestNotificationPermission();
      await _refreshPrayerState();
      if (!mounted) return;
      if (!exactGranted) {
        _snack(
            'فعّل «التنبيهات والمنبهات» من الإعدادات عشان الأذان يشتغل والتلفون مقفول.');
      }
    } else {
      await NativeBridge.cancelAdhan();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      PrayerHomePage(
        times: times,
        placeLabel: fromGps ? 'موقعي الحالي' : place.name,
        fromGps: fromGps,
        onPickPlace: _pickPlace,
        today: today,
        total: total,
        onStart: () => setState(() => tab = 1),
        adhanOn: adhanOn,
        onAdhanToggle: _toggleAdhan,
        exactGranted: exactGranted,
        onFixPermission: () async {
          await NativeBridge.openExactAlarmSettings();
          await Future<void>.delayed(const Duration(seconds: 2));
          await _refreshPrayerState();
        },
        onTestAdhan: () => NativeBridge.playAdhanNow(),
        wirdCard: KhatmaCard(
          portion: Khatma.portion(
              start: khatmaStart,
              now: DateTime.now(),
              lastPage: khatmaLastPage),
          onTap: () {
            final k = Khatma.portion(
                start: khatmaStart,
                now: DateTime.now(),
                lastPage: khatmaLastPage);
            _openMushafAt(k.startPage);
          },
        ),
        ayahCard: dailyAyah == null ? null : AyahCard(ayah: dailyAyah!),
        promoCard: kIsWeb ? const WebDownloadCard() : null,
      ),
      _TasbeehPage(
        count: count,
        today: today,
        total: total,
        flash: roundFlash,
        dhikr: dhikrItems[selectedDhikr],
        pulse: pulse,
        onTap: _tapDhikr,
        onReset: _reset,
        onChoose: () => _showDhikrPicker(),
      ),
      AdhkarPage(
        done: adhkarDone,
        onCount: _countAdhkar,
        onReset: _resetAdhkar,
      ),
      MushafPage(
        quran: quran,
        jumpPage: mushafJump,
        onPageSeen: (page) {
          if (page > khatmaLastPage) {
            setState(() => khatmaLastPage = page);
            _save();
          }
        },
      ),
      _SettingsPage(
        haptics: haptics,
        onHaptics: (v) {
          setState(() => haptics = v);
          _save();
        },
        sound: sound,
        onSound: (v) {
          setState(() => sound = v);
          _save();
          if (v) NativeBridge.tapSound();
        },
        adhanOn: adhanOn,
        onAdhan: _toggleAdhan,
        placeLabel: fromGps ? 'موقعي الحالي' : place.name,
        onPickPlace: _pickPlace,
        exactGranted: exactGranted,
        onFixPermission: () async {
          await NativeBridge.openExactAlarmSettings();
          await Future<void>.delayed(const Duration(seconds: 2));
          await _refreshPrayerState();
        },
        onTestAdhan: () => NativeBridge.playAdhanNow(),
        onLocate: _locateFromButton,
        onCheckUpdate: () => _checkUpdate(manual: true),
        onNewKhatma: _newKhatma,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Stack(children: [
          Positioned.fill(
              child: AnimatedBuilder(
                  animation: ambience,
                  builder: (_, __) =>
                      CustomPaint(painter: StarFieldPainter(ambience.value)))),
          IndexedStack(index: tab, children: pages),
        ]),
      ),
      bottomNavigationBar: NavigationBar(
        height: 70,
        backgroundColor: deep,
        indicatorColor: gold.withOpacity(.16),
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.mosque_outlined), label: 'المواقيت'),
          NavigationDestination(
              icon: Icon(Icons.radio_button_checked), label: 'السبحة'),
          NavigationDestination(
              icon: Icon(Icons.auto_awesome), label: 'الأذكار'),
          NavigationDestination(
              icon: Icon(Icons.menu_book_outlined), label: 'المصحف'),
          NavigationDestination(
              icon: Icon(Icons.tune_rounded), label: 'الإعدادات'),
        ],
      ),
    );
  }

  void _showDhikrPicker() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: deep,
        builder: (ctx) => SafeArea(
          child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(18),
              children: [
                const Text('اختر الذكر',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: ivory,
                        fontSize: 20,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                for (var i = 0; i < dhikrItems.length; i++)
                  ListTile(
                    title: Text(dhikrItems[i].title,
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: ivory, fontSize: 19)),
                    subtitle: Text(
                        'الهدف المقترح: ${dhikrItems[i].suggestedGoal}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: muted)),
                    onTap: () {
                      _chooseDhikr(i);
                      Navigator.pop(ctx);
                    },
                  ),
              ]),
        ),
      );
}

/// The download badge, and the honest line about what a tab cannot do. Shown
/// only in the web build, once, at the top of the prayer screen.
class WebDownloadCard extends StatelessWidget {
  const WebDownloadCard({super.key});

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(top: 16),
        padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
        decoration: BoxDecoration(
          color: deep,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text('إنت جوه المتصفح',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: gold, fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 7),
            const Text(
                'المصحف والأذكار والسبحة ومواقيت الصلاة شغّالين هنا. الأذان والودجت والإشعارات في تطبيق الأندرويد بس.',
                textAlign: TextAlign.right,
                style: TextStyle(color: muted, fontSize: 13, height: 1.75)),
            const SizedBox(height: 13),
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: gold, foregroundColor: ink),
                onPressed: () => openExternal(Updater.downloadUrl),
                icon: const Icon(Icons.android, size: 20),
                label: const Text('نزّل التطبيق',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ),
      );
}

class PageFrame extends StatelessWidget {
  final String title;
  final Widget child;
  const PageFrame({super.key, required this.title, required this.child});
  @override
  Widget build(BuildContext context) => Material(
        color: deep,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: ivory,
                      fontSize: 23,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .3)),
              const SizedBox(height: 14),
              Expanded(child: child),
            ],
          ),
        ),
      );
}

class _TasbeehPage extends StatelessWidget {
  final int count;
  final int today, total;
  final bool flash;
  final Dhikr dhikr;
  final AnimationController pulse;
  final VoidCallback onTap, onReset, onChoose;
  const _TasbeehPage(
      {required this.count,
      required this.today,
      required this.total,
      required this.flash,
      required this.dhikr,
      required this.pulse,
      required this.onTap,
      required this.onReset,
      required this.onChoose});

  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'السبحة',
        child: LayoutBuilder(builder: (context, box) {
          return Column(
            children: [
              const SizedBox(height: 6),
              Text(
                dhikr.title,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                    fontFamily: 'Amiri',
                    color: ivory,
                    fontSize: 28,
                    height: 1.7,
                    fontWeight: FontWeight.w700),
              ),
              TextButton.icon(
                  onPressed: onChoose,
                  icon: const Icon(Icons.keyboard_arrow_down, size: 18),
                  label: const Text('تغيير الذكر'),
                  style: TextButton.styleFrom(foregroundColor: gold)),
              Expanded(
                child: LayoutBuilder(builder: (c, rb) {
                  final side =
                      math.max(120.0, math.min(rb.maxWidth, rb.maxHeight));
                  return GestureDetector(
                    onTap: onTap,
                    child: SizedBox(
                      width: side,
                      height: side,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AnimatedBuilder(
                            animation: pulse,
                            builder: (_, __) => CustomPaint(
                              size: Size(side, side),
                              painter: TasbeehRingPainter(
                                count: count,
                                phase: pulse.value,
                                flash: flash,
                              ),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('$count',
                                  key: const Key('counter'),
                                  style: const TextStyle(
                                      color: gold,
                                      fontSize: 82,
                                      fontWeight: FontWeight.w200,
                                      height: 1.0,
                                      fontFeatures: [
                                        FontFeature.tabularFigures()
                                      ])),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 4),
              Row(
                children: <Widget>[
                  Expanded(child: _counterMetric('ذكر اليوم', arDigits(today))),
                  Container(width: 1, height: 26, color: gold.withOpacity(.14)),
                  Expanded(child: _counterMetric('الإجمالي', arDigits(total))),
                ],
              ),
              const SizedBox(height: 2),
              TextButton.icon(
                  onPressed: onReset,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('تصفير عداد الجلسة'),
                  style: TextButton.styleFrom(foregroundColor: muted)),
            ],
          );
        }),
      );
}

/// One quiet number on the tasbih screen: what he has said today, and in all.
Widget _counterMetric(String label, String value) => Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(value,
            style: const TextStyle(
                color: gold, fontSize: 20, fontWeight: FontWeight.w500)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: muted, fontSize: 11)),
      ],
    );

/// The masbaha itself. Not a ring of dots: each bead is drawn as a lit sphere —
/// a contact shadow under it, a body gradient with the light coming from the
/// upper left, a specular highlight, a warm rim on the far edge — threaded on a
/// real cord that passes behind them. The bead he is on breathes, the beads he
/// has passed hold their light, and the ones still ahead sit dark bronze with
/// only a rim, so the ring reads as an object rather than a progress bar.
class TasbeehRingPainter extends CustomPainter {
  final int count;
  final double phase;
  final bool flash;
  const TasbeehRingPainter(
      {required this.count, required this.phase, required this.flash});

  /// The ring is a 33-bead masbaha. It is not a progress bar: one tap lights
  /// exactly one bead, and the ring never shows a fraction of itself.
  static const int beads = 33;

  static const _litCore = Color(0xFFFFE7B8);
  static const _litMid = Color(0xFFD9AE63);
  static const _litEdge = Color(0xFF7A5624);
  static const _darkCore = Color(0xFF2E5040);
  static const _darkMid = Color(0xFF2E5040);
  static const _darkEdge = Color(0xFF071612);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 16;
    final n = beads;
    final round = count % n; // beads lit in this round
    final litCount = flash ? n : round;
    final currentIndex = flash ? -1 : round;
    final baseR = math.max(5.0, math.min(13.0, radius * 0.115));

    // a pool of light behind the whole masbaha
    canvas.drawCircle(
        center.translate(0, radius * 0.06),
        radius * 1.18,
        Paint()
          ..shader = RadialGradient(colors: [
            gold.withOpacity(flash ? .20 : .10),
            emerald.withOpacity(.05),
            Colors.transparent,
          ]).createShader(
              Rect.fromCircle(center: center, radius: radius * 1.2)));

    // the cord: a thin string that runs behind the beads, with its own shadow
    canvas.drawCircle(
        center.translate(0, baseR * 0.18),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, baseR * 0.18)
          ..color = const Color(0xFF000000).withOpacity(.45)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, baseR * 0.12));
    canvas.drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, baseR * 0.16)
          ..color = const Color(0xFF6B5426).withOpacity(.75));
    canvas.drawCircle(
        center.translate(0, -baseR * 0.03),
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, baseR * 0.07)
          ..color = const Color(0xFFFFE2A8).withOpacity(.20));

    // back to front, so the near (bottom) beads overlap the far ones
    final order = List<int>.generate(n, (i) => i)
      ..sort((a, b) => math
          .sin((a / n) * math.pi * 2 - math.pi / 2)
          .compareTo(math.sin((b / n) * math.pi * 2 - math.pi / 2)));

    for (final i in order) {
      final a = (i / n) * math.pi * 2 - math.pi / 2;
      final depth =
          (math.sin(a) + 1) / 2; // 0 at the top of the ring, 1 at the bottom
      final pos = center + Offset(math.cos(a) * radius, math.sin(a) * radius);
      final r = baseR * (0.88 + 0.22 * depth);
      final lit = i < litCount;
      final current = i == currentIndex;
      _bead(canvas, pos, r, lit: lit, current: current);
    }
  }

  void _bead(Canvas canvas, Offset c, double r,
      {required bool lit, required bool current}) {
    // contact shadow
    canvas.drawOval(
        Rect.fromCenter(
            center: c.translate(r * 0.20, r * 0.66),
            width: r * 1.85,
            height: r * 1.05),
        Paint()
          ..color = const Color(0xFF000000).withOpacity(lit ? .45 : .32)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.38));

    if (current) {
      final breathe = 0.55 + 0.45 * phase;
      canvas.drawCircle(
          c,
          r * (1.9 + 0.55 * phase),
          Paint()
            ..color = gold.withOpacity(.26 * breathe)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.2));
    }

    final lightAt = c + Offset(-r * 0.34, -r * 0.40);

    // body
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.36, -0.44),
            radius: 0.98,
            colors: lit
                ? const [_litCore, _litMid, _litEdge]
                : const [_darkCore, _darkMid, _darkEdge],
            stops: const [0.0, 0.55, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: r)));

    // terminator: a darker crescent on the far side rounds it off
    final far = c.translate(r * 0.32, r * 0.38);
    canvas.drawCircle(
        far,
        r * 0.95,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.45, 0.45),
            radius: 0.92,
            colors: [
              Colors.black.withOpacity(lit ? .32 : .44),
              Colors.transparent
            ],
          ).createShader(Rect.fromCircle(center: far, radius: r)));

    // rim light along the edge
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, r * 0.10)
          ..color = (lit ? const Color(0xFFFFD89A) : gold)
              .withOpacity(lit ? .55 : .22));

    // specular
    canvas.drawCircle(
        lightAt,
        r * (lit ? 0.30 : 0.20),
        Paint()
          ..color = Colors.white.withOpacity(lit ? .95 : .30)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.14));
    canvas.drawCircle(lightAt, r * (lit ? 0.13 : 0.08),
        Paint()..color = Colors.white.withOpacity(lit ? 1 : .45));

    if (lit) {
      // bounce light back into the lower half
      final bounce = c.translate(r * 0.22, r * 0.30);
      canvas.drawCircle(
          bounce,
          r * 0.55,
          Paint()
            ..shader = RadialGradient(colors: [
              const Color(0xFFFFC978).withOpacity(.22),
              Colors.transparent
            ]).createShader(Rect.fromCircle(center: bounce, radius: r * 0.55)));
    }
  }

  @override
  bool shouldRepaint(covariant TasbeehRingPainter old) =>
      old.count != count || old.phase != phase || old.flash != flash;
}

class _SettingsPage extends StatelessWidget {
  final bool haptics, sound, adhanOn, exactGranted;
  final ValueChanged<bool> onHaptics, onSound, onAdhan;
  final String placeLabel;
  final VoidCallback onPickPlace, onFixPermission, onTestAdhan, onLocate;
  final VoidCallback onCheckUpdate, onNewKhatma;
  const _SettingsPage({
    required this.haptics,
    required this.onHaptics,
    required this.sound,
    required this.onSound,
    required this.adhanOn,
    required this.onAdhan,
    required this.placeLabel,
    required this.onPickPlace,
    required this.exactGranted,
    required this.onFixPermission,
    required this.onTestAdhan,
    required this.onLocate,
    required this.onCheckUpdate,
    required this.onNewKhatma,
  });
  @override
  Widget build(BuildContext context) => PageFrame(
        title: 'الإعدادات',
        child: ListView(children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('الصلاة والأذان',
                style: TextStyle(
                    color: gold, fontSize: 13, fontWeight: FontWeight.bold)),
          ),
          ListTile(
            leading: const Icon(Icons.place_outlined, color: gold),
            title: const Text('المكان',
                textAlign: TextAlign.right, style: TextStyle(color: ivory)),
            subtitle: Text(placeLabel,
                textAlign: TextAlign.right,
                style: const TextStyle(color: muted)),
            trailing: const Icon(Icons.chevron_left, color: gold),
            onTap: onPickPlace,
          ),
          // Everything from here to the haptics switch is Android only: a tab
          // cannot use the phone's GPS, play the adhan, hold an exact alarm or
          // vibrate, so the browser build does not offer switches that do nothing.
          if (!kIsWeb) ...[
            ListTile(
              leading: const Icon(Icons.my_location, color: gold),
              title: const Text('حدد موقعي دلوقتي',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('بيحتاج إذن الموقع',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: onLocate,
            ),
            SwitchListTile(
              value: adhanOn,
              onChanged: onAdhan,
              activeColor: gold,
              secondary: const Icon(Icons.volume_up_rounded, color: gold),
              title: const Text('الأذان في وقته',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('هيأذن من سماعة التلفون في الخمس مواقيت',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
            ),
            ListTile(
              leading: Icon(
                  exactGranted ? Icons.check_circle : Icons.error_outline,
                  color: exactGranted ? gold : const Color(0xFFE0A46B)),
              title: const Text('التنبيهات والمنبهات',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text(
                  exactGranted
                      ? 'مفعّلة — الأذان هيشتغل والتلفون مقفول'
                      : 'مش مفعّلة — اضغط لتفعيلها',
                  textAlign: TextAlign.right,
                  style: const TextStyle(color: muted)),
              trailing: exactGranted
                  ? null
                  : TextButton(
                      onPressed: onFixPermission,
                      style: TextButton.styleFrom(foregroundColor: gold),
                      child: const Text('افتح')),
              onTap: exactGranted ? null : onFixPermission,
            ),
            ListTile(
              leading: const Icon(Icons.play_circle_outline, color: gold),
              title: const Text('جرّب صوت الأذان',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('بيشغل الأذان دلوقتي عشان تسمعه',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: onTestAdhan,
            ),
            const Divider(color: Color(0x334D6959)),
            SwitchListTile(
              value: sound,
              onChanged: onSound,
              activeColor: gold,
              secondary: const Icon(Icons.graphic_eq, color: gold),
              title: const Text('صوت خفيف مع كل تسبيحة',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('نقرة خشب هادية، تقدر تقفلها',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
            ),
            SwitchListTile(
              value: haptics,
              onChanged: onHaptics,
              activeColor: gold,
              secondary: const Icon(Icons.vibration, color: gold),
              title: const Text('اهتزاز عند التسبيح',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
            ),
          ],
          // Says what the app actually offers: one white app, and three papers
          // for the mushaf page, changed from the palette button there.
          const ListTile(
              leading: Icon(Icons.palette_outlined, color: gold),
              title: Text('ورق المصحف',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text(
                  'كريمي (الأساسي)، وأخضر ونيڤي — من زرار البلِت جوه المصحف',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: muted))),
          const ListTile(
              leading: Icon(Icons.info_outline, color: gold),
              title: Text('عن تذكير',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text(
                  'رفيق بسيط لذكر الله ومواقيت الصلاة والمصحف. من غير حساب ومن غير إعلانات، وكل حاجة بتشتغل من غير نت — التلاوة والتحديث بس هما اللي بيحتاجوا إنترنت.',
                  textAlign: TextAlign.right,
                  style: TextStyle(color: muted))),
          ListTile(
              leading: const Icon(Icons.restart_alt_rounded, color: gold),
              title: const Text('ابدأ ختمة جديدة',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('٦٠٤ صفحة على ٣٠ يوم، من النهاردة',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: onNewKhatma),
          ListTile(
              leading: const Icon(Icons.system_update_alt_rounded, color: gold),
              title: const Text('تحقق من التحديث',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: Text(
                  kIsWeb
                      ? 'بيفتح صفحة تنزيل التطبيق'
                      : 'لو فيه نسخة أحدث ينزّلها وينصّبها',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: onCheckUpdate),
          ListTile(
              leading: const Icon(Icons.ios_share, color: gold),
              title: const Text('شارك التطبيق',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('ابعت اللينك لصاحبك يكسب أجر',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: () => shareSakina(context)),
          ListTile(
              leading: const Icon(Icons.library_books_outlined, color: gold),
              title: const Text('المصادر والتراخيص',
                  textAlign: TextAlign.right, style: TextStyle(color: ivory)),
              subtitle: const Text('من فين نص القرآن والأذكار وصوت الأذان',
                  textAlign: TextAlign.right, style: TextStyle(color: muted)),
              onTap: () => showSourcesSheet(context)),
          const Padding(
            padding: EdgeInsets.all(15),
            child: Text('لا توجد إعلانات أو عناصر تنافس الذكر داخل التجربة.',
                textAlign: TextAlign.center,
                style: TextStyle(color: gold, fontSize: 12)),
          ),
        ]),
      );
}

/// The licences and sources, written where he can read them: what each piece
/// is, where it came from, and what the rights holder actually said about it.
void showSourcesSheet(BuildContext context) {
  const items = <List<String>>[
    [
      'نص القرآن',
      'مشروع تنزيل (Tanzil Project)، الطبعة العثمانية، www.tanzil.net. النص منقول حرفيًا كما هو في ملف المشروع، من غير أي تعديل.',
    ],
    [
      'الأذكار',
      'مستودع Morning and Evening Adhkar DB على GitHub، رخصة MIT. النصوص والأعداد والمصادر من المستودع نفسه.',
    ],
    [
      'صوت الأذان',
      'تسجيل من أرشيف الإنترنت (archive.org)، صفحة Azaan of World Mosques. الرافع حطّ عليه Public Domain Mark 1.0، وده إعلان من الرافع إن العمل مش محمي بحقوق، مش إهداء CC0 من صاحب الحق.',
    ],
    [
      'الخط',
      'خط أميري (Amiri) وخط أميري قرآن (Amiri Quran)، رخصة الخطوط الحرة OFL 1.1.',
    ],
    [
      'التفسير',
      'التفسير الميسر — إصدار مجمع الملك فهد لطباعة المصحف الشريف، منقول عن مجموعة tafsir_api المفتوحة (رخصة المستودع MIT). مرفق مع التطبيق، آية آية.',
    ],
    [
      'الترجمة',
      'Muhammad Marmaduke Pickthall، The Meaning of the Glorious Koran (1930) — ملك عام، منقول عن مجموعة quran-api (Unlicense).',
    ],
    [
      'التلاوة',
      'المنشاوي، تلاوة مرتلة. آية آية من everyayah.com، والسورة كاملة من mp3quran.net. التلاوة محتاجة إنترنت، وتقدر تنزّل السورة وتسمعها من غير نت.',
    ],
    [
      'التحديث',
      'التطبيق بيسأل GitHub عن آخر نسخة وينزّلها وينصّبها. السؤال ده وإرسال الأذان والتلاوة بس هما اللي بيستخدموا الإنترنت.',
    ],
    [
      'التطبيق',
      'مجاني، من غير إعلانات، من غير حساب، وبيشتغل من غير إنترنت. المواقيت بتتحسب على الجهاز نفسه.',
    ],
  ];
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: deep,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Text('المصادر والتراخيص',
                textAlign: TextAlign.right,
                style: TextStyle(
                    color: ivory, fontSize: 19, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            for (final it in items) ...[
              Text(it[0],
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      color: gold, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 3),
              Text(it[1],
                  textAlign: TextAlign.right,
                  style:
                      const TextStyle(color: muted, fontSize: 13, height: 1.7)),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    ),
  );
}

class StarFieldPainter extends CustomPainter {
  final double phase;
  StarFieldPainter(this.phase);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x55D2B477);
    for (int i = 0; i < 34; i++) {
      final x = ((i * 73.7) % size.width);
      final baseY = ((i * 47.3) % size.height);
      final y =
          (baseY + phase * (i.isEven ? 9 : -7) + size.height) % size.height;
      final r = 0.5 + (i % 3) * .35;
      canvas.drawCircle(Offset(x, y), r, p);
    }
  }

  @override
  bool shouldRepaint(covariant StarFieldPainter old) => old.phase != phase;
}
