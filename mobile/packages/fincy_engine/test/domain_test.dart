import 'package:fincy_engine/fincy_engine.dart';
import 'package:test/test.dart';

void main() {
  group('Paise.tryParseRupees', () {
    test('parses plain, Indian and western grouped amounts', () {
      expect(Paise.tryParseRupees('250.00'), const Paise(25000));
      expect(Paise.tryParseRupees('1,00,000.00'), const Paise(10000000));
      expect(Paise.tryParseRupees('12,345,678.00'), const Paise(1234567800));
      expect(Paise.tryParseRupees('1,499'), const Paise(149900));
      expect(Paise.tryParseRupees('499'), const Paise(49900));
      expect(Paise.tryParseRupees('1234.5'), const Paise(123450));
      expect(Paise.tryParseRupees('0.00'), const Paise(0));
    });

    test('rejects malformed amounts', () {
      for (final bad in [
        '',
        '1,2,3.00',
        '1.234',
        '12,34',
        ',100',
        '1,000.',
        'abc',
        '-5',
      ]) {
        expect(Paise.tryParseRupees(bad), isNull, reason: bad);
      }
    });

    test('adds with integer arithmetic', () {
      expect(const Paise(100) + const Paise(250), const Paise(350));
    });
  });
}
