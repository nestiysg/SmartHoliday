import 'package:flutter_test/flutter_test.dart';
import 'package:smart_holiday/trips/models.dart';

void main() {
  test('prices are ranges at most 20% wide, as the website\'s holiday_band', () {
    // the plan's own narrow range is kept
    expect(priceBand(880, 830, 990), (830, 990));
    // a range that is too wide (or missing) becomes -5% / +14% of the typical price
    expect(priceBand(1000, 500, 2000), (950, 1100));
    expect(priceBand(5940), (5600, 6700)); // rounded to tidy steps, still within 20%
    for (final typ in [12, 47, 99, 100, 460, 999, 1000, 5940, 9999, 10000, 48250]) {
      final (lo, hi) = priceBand(typ);
      expect(hi, lessThanOrEqualTo(lo * kRangeMax), reason: '$typ');
      expect(lo, lessThanOrEqualTo(typ), reason: '$typ');
      expect(hi, greaterThanOrEqualTo(lo), reason: '$typ');
    }
  });
}
