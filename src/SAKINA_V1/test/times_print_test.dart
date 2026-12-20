import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/prayer_times.dart';

void main() {
  test('Mansoura today', () {
    // Mansoura: city entry and a typical phone fix
    for (final p in <List<Object>>[
      <Object>['city', 31.0409, 31.3785],
      <Object>['gps', 31.0364, 31.3807],
    ]) {
      final t = PrayerTimes.compute(
          latitude: p[1] as double, longitude: p[2] as double, date: DateTime(2026, 12, 20));
      final s = t.day.map((e) => '${e.name} ${e.clock}').join(' | ');
      print('${p[0]}: $s');
    }
  });
}
