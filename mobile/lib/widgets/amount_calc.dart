/// The arithmetic behind the amount calculator (spec part A). Pure Dart, all
/// money in integer paise.
library;

import 'package:fincy_engine/fincy_engine.dart' show Paise;

import '../app/format.dart';

/// The largest amount an amount field takes: ₹999999999.99, the most
/// `parsePaise` reads back.
const int maxAmountPaise = 99999999999;

/// Why a sum cannot be used as an amount.
enum AmountError { divideByZero, notPositive, aboveMax }

/// Keys 0-9 and `.` type a number; the signs below join numbers.
abstract final class CalcKeys {
  static const String backspace = '⌫';
  static const String divide = '÷';
  static const String multiply = '×';
  static const String subtract = '−';
  static const String add = '+';
  static const List<String> signs = [divide, multiply, subtract, add];
}

/// An immutable sum. `×` and `÷` go before `+` and `−`, every step is rounded
/// half up to a paisa, and a trailing sign counts for nothing.
///
/// `final calc = AmountCalc().press('4').press('+').press('2'); // 600 paise`
class AmountCalc {
  /// [initialPaise] is what the field already holds: the next digit replaces
  /// it, a sign continues from it.
  AmountCalc({int initialPaise = 0, this.maxPaise = maxAmountPaise})
    : _numbers = [if (initialPaise > 0) _plain(initialPaise) else ''],
      _signs = const [],
      _fresh = initialPaise > 0;

  AmountCalc._(this._numbers, this._signs, this._fresh, this.maxPaise);

  static const int _wholeDigits = 9;
  static const int _decimals = 2;
  static final RegExp _number = RegExp(
    '^\\d{0,$_wholeDigits}(\\.\\d{0,$_decimals})?\$',
  );
  static final BigInt _hundred = BigInt.from(100);

  /// Totals are cut off here so they stay exact integers on every platform.
  static final BigInt _limit = BigInt.from(1000000000000000);

  final int maxPaise;

  /// Typed numbers, one more than [_signs]. Only the last may be empty.
  final List<String> _numbers;
  final List<String> _signs;
  final bool _fresh;

  static String _plain(int paise) {
    final fraction = paise % 100;
    final whole = '${paise ~/ 100}';
    return fraction == 0
        ? whole
        : '$whole.${fraction.toString().padLeft(_decimals, '0')}';
  }

  /// The sum after [key]. A key that cannot apply changes nothing.
  AmountCalc press(String key) {
    if (key == CalcKeys.backspace) return _back();
    if (CalcKeys.signs.contains(key)) return _sign(key);
    if (key != '.' && int.tryParse(key) == null) return this;
    var current = _fresh ? '' : _numbers.last;
    if (current == '0' && key != '.') current = '';
    if (current.isEmpty && key == '.') current = '0';
    final typed = '$current$key';
    if (!_number.hasMatch(typed)) return this;
    return _with([..._head, typed], _signs);
  }

  List<String> get _head => _numbers.sublist(0, _numbers.length - 1);

  AmountCalc _with(List<String> numbers, List<String> signs) =>
      AmountCalc._(numbers, signs, false, maxPaise);

  AmountCalc _sign(String sign) {
    if (_numbers.last.isEmpty) {
      if (_signs.isEmpty) return this;
      return _with(_numbers, [..._signs.sublist(0, _signs.length - 1), sign]);
    }
    return _with([..._numbers, ''], [..._signs, sign]);
  }

  AmountCalc _back() {
    final last = _numbers.last;
    if (last.isNotEmpty) {
      return _with([..._head, last.substring(0, last.length - 1)], _signs);
    }
    if (_signs.isEmpty) return this;
    return _with(_head, _signs.sublist(0, _signs.length - 1));
  }

  static BigInt _paise(String number) {
    final dot = number.indexOf('.');
    final whole = dot < 0 ? number : number.substring(0, dot);
    final fraction = dot < 0 ? '' : number.substring(dot + 1);
    return BigInt.parse(whole.isEmpty ? '0' : whole) * _hundred +
        BigInt.parse(fraction.padRight(_decimals, '0'));
  }

  /// Both sides are zero or more here: only `+` and `−` make negatives, and
  /// they are applied to finished terms.
  static BigInt _halfUp(BigInt top, BigInt bottom) =>
      (top * BigInt.two + bottom) ~/ (bottom * BigInt.two);

  ({BigInt total, bool byZero}) _evaluate() {
    var total = BigInt.zero;
    var term = _paise(_numbers.first);
    var adding = true;
    var byZero = false;
    for (var i = 0; i < _signs.length; i++) {
      final typed = _numbers[i + 1];
      if (typed.isEmpty) break;
      final value = _paise(typed);
      switch (_signs[i]) {
        case CalcKeys.multiply:
          term = _halfUp(term * value, _hundred);
        case CalcKeys.divide:
          if (value == BigInt.zero) {
            byZero = true;
          } else {
            term = _halfUp(term * _hundred, value);
          }
        default:
          total += adding ? term : -term;
          adding = _signs[i] == CalcKeys.add;
          term = value;
      }
    }
    total += adding ? term : -term;
    if (total > _limit) total = _limit;
    if (total < -_limit) total = -_limit;
    return (total: total, byZero: byZero);
  }

  /// The live total, which may be zero, negative or too large.
  int get totalPaise => _evaluate().total.toInt();

  /// Nothing typed yet.
  bool get isEmpty => _signs.isEmpty && _numbers.first.isEmpty;

  /// True once a sign was pressed: there is a sum line to show.
  bool get hasSum => _signs.isNotEmpty;

  AmountError? get error {
    final (:total, :byZero) = _evaluate();
    if (byZero) return AmountError.divideByZero;
    if (total > BigInt.from(maxPaise)) return AmountError.aboveMax;
    if (total <= BigInt.zero) return AmountError.notPositive;
    return null;
  }

  /// The amount to use, or null while there is an [error].
  int? get paise => error == null ? totalPaise : null;

  /// The largest whole amount it takes; rounded down, so it is never refused.
  String get maxText => formatRupees(Paise(maxPaise ~/ 100 * 100));

  static String _grouped(String number) {
    final dot = number.indexOf('.');
    final whole = dot < 0 ? number : number.substring(0, dot);
    final rupees = formatRupees(Paise((int.tryParse(whole) ?? 0) * 100));
    return '${rupees.substring(1)}${dot < 0 ? '' : number.substring(dot)}';
  }

  /// What was typed: `4,200 + 180 × 2`. Empty while there is no sign.
  String get sumText {
    if (!hasSum) return '';
    final text = StringBuffer(_grouped(_numbers.first));
    for (var i = 0; i < _signs.length; i++) {
      text.write(' ${_signs[i]}');
      if (_numbers[i + 1].isNotEmpty) {
        text.write(' ${_grouped(_numbers[i + 1])}');
      }
    }
    return '$text';
  }

  /// The big figure: a single number as typed (`₹12.5`), else the total.
  String get totalText {
    if (!hasSum) return '₹${_grouped(_numbers.first)}';
    return formatTypedRupees(Paise(totalPaise));
  }
}
