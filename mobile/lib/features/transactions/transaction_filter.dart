import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../transaction/entry_display.dart';

/// The date presets of the filter.
enum DatePreset { any, week, thisMonth, lastMonth }

/// Days of the "last 7 days" preset.
const _weekDays = 7;

/// What the search box and the filter chips ask for.
class TransactionFilter {
  const TransactionFilter({
    this.query = '',
    this.category,
    this.direction,
    this.date = DatePreset.any,
    this.unsureOnly = false,
  });

  final String query;

  /// Null for every category.
  final String? category;

  /// [Direction.debit] shows spend only and [Direction.credit] income only, by
  /// the entry's effective class, so transfers and card bills (and rows still
  /// to review) appear under neither; null shows everything.
  final Direction? direction;
  final DatePreset date;

  /// Only payments Fincy is unsure it read right.
  final bool unsureOnly;

  bool get isActive =>
      query.trim().isNotEmpty ||
      category != null ||
      direction != null ||
      date != DatePreset.any ||
      unsureOnly;
}

/// The amount as typed into a search box: no rupee sign, commas or spaces.
String _plainAmount(String text) => text.replaceAll(RegExp(r'[₹,\s]'), '');

bool _matchesQuery(LedgerEntry e, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if ((e.counterparty ?? '').toLowerCase().contains(q)) return true;
  if ((e.upiId ?? '').toLowerCase().contains(q)) return true;
  final amount = _plainAmount(q);
  return amount.isNotEmpty &&
      _plainAmount(formatRupees(e.amount, paise: true)).contains(amount);
}

bool _inDate(LedgerEntry e, DatePreset preset, DateTime nowUtc) {
  final at = e.occurredAt;
  return switch (preset) {
    DatePreset.any => true,
    DatePreset.week => !at.isBefore(
      nowUtc.subtract(const Duration(days: _weekDays)),
    ),
    DatePreset.thisMonth => !at.isBefore(istMonthStartUtc(nowUtc)),
    DatePreset.lastMonth =>
      !at.isBefore(istMonthStartUtc(nowUtc, monthsBack: 1)) &&
          at.isBefore(istMonthStartUtc(nowUtc)),
  };
}

/// Whether [e] belongs under the Spent ([Direction.debit]) or Received
/// ([Direction.credit]) chip; always true for null (All).
bool matchesDirection(LedgerEntry e, Direction? direction) =>
    switch (direction) {
      null => true,
      Direction.debit => e.ledgerClass == LedgerClass.spend,
      Direction.credit => e.ledgerClass == LedgerClass.income,
      Direction.unknown => false,
    };

/// The entries that pass [filter], in their order. [nowUtc] anchors the date
/// presets.
List<LedgerEntry> filterEntries(
  List<LedgerEntry> entries,
  TransactionFilter filter,
  DateTime nowUtc,
) => [
  for (final e in entries)
    if ((filter.category == null || e.category == filter.category) &&
        matchesDirection(e, filter.direction) &&
        (!filter.unsureOnly || e.showsUnsure) &&
        _inDate(e, filter.date, nowUtc) &&
        _matchesQuery(e, filter.query))
      e,
];

/// Months of history a Free user sees: this one and the two before it.
const freeHistoryMonths = 3;

/// The first instant a Free user can see.
DateTime freeHistoryStartUtc(DateTime nowUtc) =>
    istMonthStartUtc(nowUtc, monthsBack: freeHistoryMonths - 1);
