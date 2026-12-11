import 'split_plan.dart';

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

/// Unit of [SplitCalc.left]: paise, basis points (1/100 of a percent) or none
/// (shares have no target to miss).
enum SplitUnit { paise, basisPoints, none }

/// Outcome of [computeSplit]. [shares] is set only when the split adds up and
/// no share is negative. [left] is target minus sum in [unit]: positive is
/// left to give out, negative is over.
class SplitCalc {
  const SplitCalc({
    this.shares,
    this.left = 0,
    this.unit = SplitUnit.paise,
    this.negative = false,
  });

  final List<int>? shares;
  final int left;
  final SplitUnit unit;
  final bool negative;
}

/// Splits [total] paise in proportion to [weights] (largest remainder). The
/// result sums exactly to [total]; ties go to the earlier index. All-zero
/// weights give all zeros.
List<int> apportion(int total, List<int> weights) {
  final sum = weights.fold(0, (a, b) => a + b);
  if (sum == 0) return List.filled(weights.length, 0);
  final result = [for (final w in weights) total * w ~/ sum];
  final remainders = [for (final w in weights) total * w % sum];
  final order = List.generate(weights.length, (i) => i)
    ..sort((a, b) {
      final byRemainder = remainders[b].compareTo(remainders[a]);
      return byRemainder != 0 ? byRemainder : a.compareTo(b);
    });
  final leftover = total - result.fold(0, (a, b) => a + b);
  for (var i = 0; i < leftover; i++) {
    result[order[i]]++;
  }
  return result;
}

/// Paise per person in [ids] order (`ids[0]` is 'me') for [plan].
SplitCalc computeSplit({
  required int total,
  required List<String> ids,
  required SplitPlan plan,
}) {
  final inputs = [for (final id in ids) plan.inputs[id] ?? 0];
  final sum = inputs.fold(0, (a, b) => a + b);
  switch (plan.type) {
    case SplitType.equal:
      final inIds = [
        for (final id in ids)
          if (!plan.out.contains(id)) id,
      ];
      if (inIds.isEmpty) return SplitCalc(left: total);
      final parts = equalShares(total, inIds.length);
      var next = 0;
      return SplitCalc(
        shares: [
          for (final id in ids) plan.out.contains(id) ? 0 : parts[next++],
        ],
      );
    case SplitType.exact:
      if (sum != total) return SplitCalc(left: total - sum);
      return SplitCalc(shares: inputs);
    case SplitType.percent:
      if (sum != 10000) {
        return SplitCalc(left: 10000 - sum, unit: SplitUnit.basisPoints);
      }
      return SplitCalc(
        shares: apportion(total, inputs),
        unit: SplitUnit.basisPoints,
      );
    case SplitType.shares:
      if (sum == 0) return const SplitCalc(unit: SplitUnit.none);
      return SplitCalc(shares: apportion(total, inputs), unit: SplitUnit.none);
    case SplitType.adjust:
      final base = total - sum;
      if (base < 0) return const SplitCalc(negative: true);
      final parts = equalShares(base, ids.length);
      final shares = [
        for (var i = 0; i < ids.length; i++) parts[i] + inputs[i],
      ];
      if (shares.any((s) => s < 0)) return const SplitCalc(negative: true);
      return SplitCalc(shares: shares);
  }
}
