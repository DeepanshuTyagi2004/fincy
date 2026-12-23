import 'package:fincy/widgets/amount_calc.dart';
import 'package:flutter_test/flutter_test.dart';

AmountCalc _type(String keys, {int initial = 0, int max = maxAmountPaise}) =>
    keys
        .split('')
        .fold(
          AmountCalc(initialPaise: initial, maxPaise: max),
          (calc, key) => calc.press(key),
        );

void main() {
  test('multiply and divide go before add and subtract', () {
    expect(_type('2+3×4').paise, 1400);
    expect(_type('10−6÷2').paise, 700);
    expect(_type('2×3+4×5−1').paise, 2500);
  });

  test('the total is live and a trailing sign counts for nothing', () {
    final calc = _type('420+180×');
    expect(calc.paise, 60000);
    expect(calc.sumText, '420 + 180 ×');
    expect(calc.totalText, '₹600');
  });

  test('integer paise: no float drift, half up to a paisa', () {
    expect(_type('0.1+0.2').paise, 30);
    expect(_type('10÷3').paise, 333);
    expect(_type('20÷3').paise, 667);
    expect(_type('0.01÷2').paise, 1);
    expect(_type('0.05×0.1').paise, 1);
    expect(_type('100÷3×3').paise, 9999);
  });

  test('at most two decimals, nine whole digits, one dot', () {
    expect(_type('1.234').paise, 123);
    expect(_type('1.2.3').paise, 123);
    expect(_type('1234567890').paise, 12345678900);
    expect(_type('.5').paise, 50);
    expect(_type('007').totalText, '₹7');
    expect(_type('12.').totalText, '₹12.');
    expect(_type('123456.5').totalText, '₹1,23,456.5');
  });

  test('a second sign replaces the first and a leading sign is ignored', () {
    expect(_type('+−5').paise, 500);
    expect(_type('9+−4').paise, 500);
  });

  test('backspace removes a digit, then the sign', () {
    final calc = _type('12+3').press(CalcKeys.backspace);
    expect(calc.sumText, '12 +');
    final shorter = calc.press(CalcKeys.backspace);
    expect(shorter.sumText, '');
    expect(shorter.paise, 1200);
    expect(shorter.press(CalcKeys.backspace).paise, 100);
  });

  test('each error has its name', () {
    expect(_type('5÷0').error, AmountError.divideByZero);
    expect(_type('5÷0.5').error, isNull);
    expect(_type('5−5').error, AmountError.notPositive);
    expect(_type('5−9').error, AmountError.notPositive);
    expect(_type('5−9').totalText, '−₹4');
    expect(_type('').error, AmountError.notPositive);
    expect(_type('').isEmpty, isTrue);
    expect(_type('101', max: 10000).error, AmountError.aboveMax);
    expect(_type('100', max: 10000).paise, 10000);
    expect(_type('999999999×999999999×999999999').error, AmountError.aboveMax);
    expect(_type('5÷0').paise, isNull);
  });

  test('the initial amount: a digit replaces it, a sign continues it', () {
    expect(_type('', initial: 124050).totalText, '₹1,240.50');
    expect(_type('7', initial: 124050).paise, 700);
    expect(_type('+10', initial: 124050).paise, 125050);
    expect(_type('.5', initial: 124050).paise, 50);
  });

  test('a term above the largest amount can still be divided back down', () {
    final calc = _type('50000000×500000÷1000000');
    expect(calc.paise, 2500000000);
    expect(calc.error, isNull);
  });
}
