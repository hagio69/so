import 'package:flutter_test/flutter_test.dart';
import 'package:schedule_so/models/schedule_item.dart';

void main() {
  test('formatMin', () {
    expect(formatMin(0), '00:00');
    expect(formatMin(9 * 60 + 5), '09:05');
  });

  test('weekdaysSummary', () {
    expect(weekdaysSummary([1, 2, 3, 4, 5]), '평일');
    expect(weekdaysSummary([6, 7]), '주말');
  });
}
