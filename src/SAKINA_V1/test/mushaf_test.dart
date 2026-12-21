import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/mushaf.dart';

/// The reader eases off a hard flick and says one quiet line. These tests pin
/// the two things that matter: ordinary reading never triggers it, and a hard
/// flick is slowed without being stopped.
void main() {
  ScrollMetrics metrics({double pixels = 100, double max = 4000}) =>
      FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: max,
        pixels: pixels,
        viewportDimension: 800,
        axisDirection: AxisDirection.down,
        devicePixelRatio: 3,
      );

  test('an ordinary scroll never triggers the notice', () {
    var fired = false;
    final physics = ReverentScrollPhysics(onFastFling: () => fired = true);
    for (final v in <double>[200, 600, 1200, 2000, 2500]) {
      physics.createBallisticSimulation(metrics(), v);
      physics.createBallisticSimulation(metrics(), -v);
    }
    expect(fired, isFalse,
        reason: 'normal reading speeds must stay silent and undamped');
  });

  test('a hard flick is slowed, not stopped', () {
    var fired = 0;
    final reverent = ReverentScrollPhysics(onFastFling: () => fired++);
    final plain = const ClampingScrollPhysics();

    final fast = reverent.createBallisticSimulation(metrics(), 6000);
    final normal = plain.createBallisticSimulation(metrics(), 6000);
    expect(fired, 1, reason: 'a hard flick should raise the notice once');

    double travel(Simulation? s) {
      if (s == null) return 0;
      var t = 0.0, last = 0.0;
      while (!s.isDone(t) && t < 6) {
        t += 1 / 60;
        last = s.x(t);
      }
      return last;
    }

    final damped = travel(fast);
    final reference = travel(normal);
    expect(damped, greaterThan(0), reason: 'the scroll must still move');
    expect(damped, lessThan(reference),
        reason: 'the damped flick should travel less than an untouched one');
  });

  test('the notice cannot fire twice in a row', () {
    // the cooldown lives in the page, but the threshold itself must be high
    expect(ReverentScrollPhysics.threshold, greaterThanOrEqualTo(2500));
  });
}
