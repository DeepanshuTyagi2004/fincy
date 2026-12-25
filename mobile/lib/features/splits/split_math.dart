import 'split_plan.dart';

export '../../app/money_input.dart' show paiseToField, paiseToInput, parsePaise;

/// The most one split or settle-up can be, ₹1,00,00,000: the server refuses
/// more.
const int maxSplitPaise = 1000000000;

/// The least a split, or what one person owes from it, can be (#257): less
/// would show as ₹0 or be a debt nobody can see.
const int minSplitPaise = 100;

/// A balance as people see it: under 50 paise it reads "₹0", so it is nothing
/// owed (#257). The server leaves the same balances out.
int openPaise(int paise) => paise.abs() < 50 ? 0 : paise;

/// Equal shares of [total] paise among [count] people. The remainder paise go
/// one each to the first people, so the shares always sum to [total].
List<int> equalShares(int total, int count) {
  final base = total ~/ count;
  final extra = total % count;
  return [for (var i = 0; i < count; i++) base + (i < extra ? 1 : 0)];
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
    this.tooSmall = false,
  });

  final List<int>? shares;
  final int left;
  final SplitUnit unit;
  final bool negative;

  /// Adds up, but someone would owe less than [minSplitPaise].
  final bool tooSmall;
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

/// Paise per person in [ids] order (`ids[0]` is 'me') for [plan]. A share under
/// [minSplitPaise] that someone would owe is refused unless [allowSmall]; the
/// payer owes nobody, so theirs can be any size.
SplitCalc computeSplit({
  required int total,
  required List<String> ids,
  required SplitPlan plan,
  bool allowSmall = false,
}) {
  final calc = _divide(total: total, ids: ids, plan: plan);
  final shares = calc.shares;
  if (allowSmall || shares == null) return calc;
  for (final (i, share) in shares.indexed) {
    if (ids[i] != plan.payerId && share > 0 && share < minSplitPaise) {
      return SplitCalc(unit: calc.unit, tooSmall: true);
    }
  }
  return calc;
}

SplitCalc _divide({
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
