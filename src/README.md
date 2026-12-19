# SAKINA — سكينة

A cinematic, Arabic-first, offline Flutter app for dhikr, prayer times and the adhan.

## What is in 1.1.0
- **Prayer times, offline.** Computed on the phone from its location with the
  Egyptian General Authority of Survey method (fajr 19.5°, isha 17.5°, dhuhr +1
  minute, Shafi asr). No network, no API, no account. The maths lives in
  `lib/prayer_times.dart` and is unit-tested against the adhan-js reference
  implementation across five Egyptian cities and five dates
  (`test/prayer_times_test.dart`). If that test fails, do not ship.
- **Location with a fallback.** The phone's own location service through a small
  native bridge; if location is off or refused, a built-in list of Egyptian
  governorate capitals in `lib/cities.dart` keeps the app working, and he can pin
  his home town instead of where he is standing.
- **The adhan actually plays.** Each prayer is scheduled with Android's exact
  alarm; a broadcast receiver wakes a foreground service that plays the bundled
  adhan through the speaker and stops at the end. Alarms are re-scheduled after a
  reboot and whenever the app opens. Ten days ahead are kept scheduled.
- **Prayer-first home screen.** Next prayer and how long is left, the five times
  for today, the masbaha underneath, in SAKINA's own emerald and gold.
- The V1 sections are all still there: tasbeeh, adhkar library, stats, settings.
- Still offline, free, no account, no ads, no music.


## What is in 1.3.0
- **Ayah of the day.** 36 ayat, text taken from the Tanzil Project Quran text (Uthmani) by reference and never typed by hand; `test/quran_text_test.dart` re-reads the bundled source file and fails the build if any reference is missing or the text differs by a character. Shown once a day, same all day, one quiet card on the home screen with «سورة … · آية …» and nothing else. Attribution and the tanzil.net link are in About, as Tanzil's terms require. The full text ships at `ci/quran/quran_uthmani.txt` for the test.
- **Morning and evening adhkar** with a counter per item. Wording, counts and hadith sources come verbatim from the MIT-licensed dataset https://github.com/Seen-Arabic/Morning-And-Evening-Adhkar-DB (Hisn al-Muslim). Counts are only the ones the source states, and each item shows its source.
- **Daily wird** on the home screen: today's dhikr against a 100 target, and what he missed yesterday.
- **Weekly and monthly stats**: streak, 7-day and 30-day totals and active days, with bars.
- **Home-screen widget** with the next prayer, its time and today's count. It reads a snapshot the app writes; it never computes anything itself.
- **New tasbih screen**: the bead ring is the whole screen and fills with light as he counts.
- **Tap sound**, synthesised (75 ms wooden bead, -14 dBFS peak, slight pitch variation), switchable.
- **Louder adhan** at playback (+2 dB loudness enhancer on a -2.2 dBFS master, so it cannot clip).

## Fonts
`assets/fonts/Amiri-Regular.ttf` and `Amiri-Bold.ttf` (SIL Open Font License) carry the Quran text, the adhkar and the dhikr.

## Permissions the app asks for
- **Location** — to compute the times for where he is. Refusing is fine; pick a
  city instead.
- **Notifications** — for the ongoing "adhan is playing" notification with a stop
  button.
- **Alarms & reminders** (Android 12 only) — so the adhan fires exactly on time
  with the screen off. Android 13+ grants this from `USE_EXACT_ALARM`.
- On some phones (Xiaomi, Oppo, Samsung) the app also needs to be excluded from
  battery saving, otherwise the system can delay the alarm.

## Adhan audio
`ci/assets/adhan.ogg` is "Beautiful adhan" from Wikimedia Commons, dedicated to
the public domain under CC0 1.0 by its uploader:
https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg
CC0 allows copying, modifying and redistributing, commercial use included, with
no attribution required. It is a placeholder the user can replace in a later
version with his own recording.

## Build a release APK
Requires Flutter stable and Android SDK, on a computer or a CI runner:

```bash
flutter create --platforms=android --org com.sakina --project-name sakina .
python3 ci/patch_android.py     # native adhan, location, manifest permissions
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release
```

APK output: `build/app/outputs/flutter-apk/app-release.apk`.

`ci/patch_android.py` is idempotent: it copies the Kotlin sources in
`ci/native/` into the generated Android project, drops `adhan.ogg` into
`android/app/src/main/assets/`, and adds the permissions, receiver and service
to `AndroidManifest.xml`. The GitHub workflow at
`.github/workflows/android-apk.yml` runs all of this, and only runs
`flutter create` when the `android` folder is missing, so the native additions
are never overwritten.

## Religious-content policy
The starter library is intentionally small. General dhikr is distinguished from
claims about specific virtues or counts. Expand only after verifying exact Arabic
wording, counts, and references from reliable sources. App goals are optional and
are not presented as obligations or measures of acceptance.

## Build status
Source package only. No APK is claimed until an actual Android release build
succeeds and is installed on a phone.
