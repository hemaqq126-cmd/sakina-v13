import 'package:flutter_test/flutter_test.dart';
import 'package:sakina/main.dart' show adhanReminder;

void main() {
  test('the adhan reminder comes from the bundle with its reference', () {
    final r = adhanReminder();
    print('REMINDER: $r');
    expect(r, isNotEmpty);
    expect(r.contains('—'), isTrue);
  });
}
