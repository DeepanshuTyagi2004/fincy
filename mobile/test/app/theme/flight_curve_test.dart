import 'package:fincy/app/theme/flight_curve.dart';
import 'package:fincy/app/theme/swipe_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const eps = 1e-4;
  double slopeAt(FlightCurve c, double t) =>
      (c.transform(t + eps) - c.transform(t)) / eps;

  test('starts at 0 and ends at 1 with the given start slope', () {
    for (final m0 in [0.0, .23, 1.0, 2.0, 3.0]) {
      final curve = FlightCurve(m0);
      expect(curve.transform(0), 0);
      expect(curve.transform(1), closeTo(1, 1e-9));
      expect(slopeAt(curve, 0), closeTo(m0, 1e-3));
    }
  });

  test('eases to a stop and never goes back or past 1', () {
    for (final m0 in [0.0, .5, 1.0, 2.0, 2.5, 3.0]) {
      final curve = FlightCurve(m0);
      expect(slopeAt(curve, 1 - 2 * eps), closeTo(0, 1e-3));
      var last = 0.0;
      for (var i = 1; i <= 200; i++) {
        final v = curve.transform(i / 200);
        expect(v, greaterThanOrEqualTo(last));
        expect(v, lessThanOrEqualTo(1 + 1e-9));
        last = v;
      }
    }
  });

  test('the start slope is kept within the most a rising curve allows', () {
    expect(FlightCurve(10).start, SwipeTokens.flightMaxSlope);
    expect(FlightCurve(-1).start, 0);
  });
}
