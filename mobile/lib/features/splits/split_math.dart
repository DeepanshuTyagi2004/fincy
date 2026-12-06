/// Equal shares of [total] paise among [count] people. The remainder paise go
/// one each to the first people, so the shares always sum to [total].
List<int> equalShares(int total, int count) {
  final base = total ~/ count;
  final extra = total % count;
  return [for (var i = 0; i < count; i++) base + (i < extra ? 1 : 0)];
}

/// Rupees typed by the user to paise: `1240`, `1240.5` and `1240.50` work.
/// Null for empty input, a non-number, a zero amount or more than two
/// decimals.
int? parsePaise(String text) {
  final match = RegExp(r'^(\d{1,9})(?:\.(\d{1,2}))?$').firstMatch(text.trim());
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
