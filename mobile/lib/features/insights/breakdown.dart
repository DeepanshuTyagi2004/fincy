import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../app/theme/home_tokens.dart';
import '../transaction/entry_display.dart';

/// One share of the month's spending (by category) or income (by payer).
class Slice {
  const Slice({
    required this.key,
    required this.amount,
    this.previous = const Paise(0),
    this.isOther = false,
    this.categories = const {},
    this.payers = const {},
  });

  /// The engine category (spending) or the payer's name (income).
  final String key;
  final Paise amount;

  /// The same slice in the month before: the same category or payer, and for
  /// "other" the same set of smaller ones and uncategorised spending.
  final Paise previous;

  /// The slice that gathers every smaller one.
  final bool isOther;

  /// The engine categories the slice sums (spending only): its own, or for
  /// "other" the smaller ones and the uncategorised.
  final Set<String> categories;

  /// The payers the slice sums (income only): its own, or for "other" the
  /// smaller ones and income with no payer, which is ''.
  final Set<String> payers;
}

/// The IST month's [spent] (else received) entries grouped and sorted largest
/// first, each with its amount in the month before. At most
/// [InsightsTokens.maxSlices] slices: the smaller ones, and any uncategorised
/// spending, are summed into one "other" slice at the end.
List<Slice> breakdown(
  List<LedgerEntry> entries, {
  required int year,
  required int month,
  required bool spent,
}) {
  final sums = _sums(entries, year, month, spent);
  // DateTime rolls month 0 back to December of the year before.
  final before = DateTime.utc(year, month - 1);
  final last = _sums(entries, before.year, before.month, spent);
  var other = sums.remove('') ?? 0;
  var otherBefore = last[''] ?? 0;
  final sorted = sums.entries.toList()
    ..sort((a, b) {
      final byAmount = b.value.compareTo(a.value);
      return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
    });
  final fits = sorted.length + (other > 0 ? 1 : 0) <= InsightsTokens.maxSlices;
  final keep = sorted
      .take(fits ? sorted.length : InsightsTokens.maxSlices - 1)
      .toList();
  for (final e in sorted.skip(keep.length)) {
    other += e.value;
    otherBefore += last[e.key] ?? 0;
  }
  return [
    for (final e in keep)
      Slice(
        key: e.key,
        amount: Paise(e.value),
        previous: Paise(last[e.key] ?? 0),
        categories: spent ? {e.key} : const {},
        payers: spent ? const {} : {e.key},
      ),
    if (other > 0)
      Slice(
        key: '',
        amount: Paise(other),
        previous: Paise(otherBefore),
        isOther: true,
        categories: spent
            ? {defaultCategory, for (final e in sorted.skip(keep.length)) e.key}
            : const {},
        payers: spent
            ? const {}
            : {'', for (final e in sorted.skip(keep.length)) e.key},
      ),
  ];
}

/// Paise per category (or payer) in one IST month; uncategorised spending and
/// income with no payer sit under ''.
Map<String, int> _sums(
  List<LedgerEntry> entries,
  int year,
  int month,
  bool spent,
) {
  final wanted = spent ? LedgerClass.spend : LedgerClass.income;
  final sums = <String, int>{};
  for (final e in entries) {
    final at = istNow(e.occurredAt);
    if (e.ledgerClass != wanted || at.year != year || at.month != month) {
      continue;
    }
    final key = spent ? e.category : (e.payee ?? '');
    sums.update(
      spent && key == defaultCategory ? '' : key,
      (v) => v + e.amount.value,
      ifAbsent: () => e.amount.value,
    );
  }
  return sums;
}
