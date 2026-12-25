/// Typed amounts: rupee text to integer paise and back. Shared by features and
/// the amount calculator in `lib/widgets/`.
library;

import 'package:fincy_engine/fincy_engine.dart' show Paise;

import 'format.dart';

/// Rupees typed by the user to paise: `1240`, `1,240.5` and `1240.50` work.
/// Null for empty input, a non-number, a zero amount or more than two
/// decimals.
int? parsePaise(String text) {
  final match = RegExp(
    r'^(\d{1,9})(?:\.(\d{1,2}))?$',
  ).firstMatch(text.replaceAll(',', '').trim());
  if (match == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final paise = int.parse(match.group(1)!) * 100 + int.parse(fraction);
  return paise > 0 ? paise : null;
}

/// Paise as an editable rupee string: 124000 -> `1240`, 124050 -> `1240.50`.
String paiseToInput(int paise) {
  final whole = paise ~/ 100;
  final fraction = paise % 100;
  return fraction == 0
      ? '$whole'
      : '$whole.${fraction.toString().padLeft(2, '0')}';
}

/// Paise as an amount field shows it, grouped and exact, because the field is
/// read back as the amount: 214000 -> `2,140`, 124050 -> `1,240.50`.
String paiseToField(int paise) =>
    formatTypedRupees(Paise(paise)).replaceFirst('₹', '');
