import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

void main() {
  test('the last complete IST month, across a year end', () {
    final dec = lastCompleteIstMonth(DateTime.utc(2026, 12, 10));
    expect(dec.fromUtc, DateTime.utc(2026, 10, 31, 18, 30));
    expect(dec.toUtc, DateTime.utc(2026, 11, 30, 18, 30));
    final jan = lastCompleteIstMonth(DateTime.utc(2027, 1, 10));
    expect(jan.fromUtc, DateTime.utc(2026, 11, 30, 18, 30));
  });

  test('one rounding rule: nearest percent, none without income', () {
    expect(savingsPercentOf(39501, 100000), 40);
    expect(savingsPercentOf(-40000, 100000), -40);
    expect(savingsPercentOf(-1, 0), isNull);
  });
}
