import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';
import '../../app/theme/habits_tokens.dart';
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
    this.from,
    this.to,
    this.weekday,
    this.band,
  });

  /// The filter a link such as [Routes.transactionsFiltered] asks for: `from`
  /// and `to` are `YYYY-MM-DD` IST days (both included), `weekday` 1 (Monday)
  /// to 7, `band` 0 to 11 (two hours each from 06:00 IST), `category` and
  /// `dir=spent` (spend only) and `unsure=1`. A value that does not parse is left out.
  factory TransactionFilter.fromQuery(Map<String, String> q) {
    DateTime? day(String? v) {
      final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(v ?? '');
      return m == null
          ? null
          : DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    }

    int? inRange(String key, int min, int max) {
      final v = int.tryParse(q[key] ?? '');
      return v != null && v >= min && v <= max ? v : null;
    }

    return TransactionFilter(
      category: q['category'],
      direction: q['dir'] == 'spent' ? Direction.debit : null,
      unsureOnly: q['unsure'] == '1',
      from: day(q['from']),
      to: day(q['to']),
      weekday: inRange('weekday', DateTime.monday, DateTime.sunday),
      band: inRange('band', 0, HabitsTokens.heatCols - 1),
    );
  }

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

  /// First and last IST day shown, as UTC-flagged midnights; null for open.
  final DateTime? from;
  final DateTime? to;

  /// IST weekday (1 Monday to 7) and two-hour band (0 to 11 from 06:00 IST)
  /// of the payment, as on the habits heatmap.
  final int? weekday;
  final int? band;

  /// The part a chart link set, which the filter pills cannot show or change.
  bool get hasLinkedPart =>
      from != null || to != null || weekday != null || band != null;

  /// A part that makes the list a slice of the month, so the summary totals
  /// the rows shown instead of the whole month.
  bool get narrowsMonth =>
      hasLinkedPart || category != null || date != DatePreset.any || unsureOnly;

  /// The same filter with the chart-link part cleared.
  TransactionFilter withoutLinkedPart() => TransactionFilter(
    query: query,
    category: category,
    direction: direction,
    date: date,
    unsureOnly: unsureOnly,
  );

  bool get isActive =>
      hasLinkedPart ||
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

bool _inLinked(LedgerEntry e, TransactionFilter f) {
  if (!f.hasLinkedPart) return true;
  final ist = istNow(e.occurredAt);
  final day = DateTime.utc(ist.year, ist.month, ist.day);
  if (f.from != null && day.isBefore(f.from!)) return false;
  if (f.to != null && day.isAfter(f.to!)) return false;
  if (f.weekday != null && ist.weekday != f.weekday) return false;
  return f.band == null ||
      ((ist.hour - HabitsTokens.firstBandHour) % Duration.hoursPerDay) ~/
              HabitsTokens.bandHours ==
          f.band;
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
        _inLinked(e, filter) &&
        _matchesQuery(e, filter.query))
      e,
];

/// Months of history a Free user sees: this one and the two before it.
const freeHistoryMonths = 3;

/// The first instant a Free user can see.
DateTime freeHistoryStartUtc(DateTime nowUtc) =>
    istMonthStartUtc(nowUtc, monthsBack: freeHistoryMonths - 1);
