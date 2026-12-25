import 'package:fincy_engine/fincy_engine.dart';

import '../../app/categories.dart';
import '../../app/format.dart';
import '../../app/subcategories.dart';
import '../../app/theme/habits_tokens.dart';
import '../transaction/entry_display.dart';
import 'insight_query.dart';

/// The date presets of the filter.
enum DatePreset { any, week, thisMonth, lastMonth }

/// Days of the "last 7 days" preset.
const _weekDays = 7;

/// What the search box and the filter chips ask for.
class TransactionFilter {
  const TransactionFilter({
    this.query = '',
    this.category,
    this.subcategory,
    this.direction,
    this.date = DatePreset.any,
    this.unsureOnly = false,
    this.from,
    this.to,
    this.weekday,
    this.band,
    this.spendKey,
    this.insight,
    this.needsReviewOnly = false,
    this.payers,
    this.ids,
    this.title,
  });

  /// The filter a link such as [Routes.transactionsFiltered] asks for: `from`
  /// and `to` are `YYYY-MM-DD` IST days (both included), `weekday` 1 (Monday)
  /// to 7, `band` 0 to 11 (two hours each from 06:00 IST), `category`, `sub`
  /// (a subcategory of it; empty for none set) and
  /// `dir=spent` (spend only), `unsure=1`, and `merchant` (a merchant id) or
  /// `payee` (a normalised payee), the group a Top spends row stands for, and
  /// `ids` (a comma list of payment ids) with `title` (the card's name), the
  /// payments behind a card. A value that does not parse is left out.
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

    final insight = insightFromQuery(q);
    return TransactionFilter(
      category: q['category'],
      // A key means nothing without a category to belong to.
      subcategory: q['category'] == null && insight == null ? null : q['sub'],
      direction: switch (q['dir']) {
        'spent' => Direction.debit,
        'received' => Direction.credit,
        _ => null,
      },
      unsureOnly: q['unsure'] == '1',
      needsReviewOnly: q['review'] == '1',
      from: day(q['from']),
      to: day(q['to']),
      weekday: inRange('weekday', DateTime.monday, DateTime.sunday),
      band: inRange('band', 0, HabitsTokens.heatCols - 1),
      spendKey: q['merchant'] != null
          ? spendGroupKey(merchantId: q['merchant'])
          : q['payee'] == null
          ? null
          : spendGroupKey(counterparty: q['payee']),
      insight: insight,
      payers: payersFromQuery(q),
      ids: _idsFromQuery(q['ids']),
      title: (q['title'] ?? '').trim().isEmpty ? null : q['title'],
    );
  }

  final String query;

  /// Null for every category.
  final String? category;

  /// Null for any subcategory, '' for the payments with none.
  final String? subcategory;

  /// [subcategory], or null (any) when the chosen [category] no longer has
  /// it: an own one that was deleted.
  String? get activeSubcategory {
    final sub = subcategory;
    final of = category;
    if (sub == null || sub.isEmpty || of == null) return sub;
    return subcategoriesOf(of).contains(sub) ? sub : null;
  }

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

  /// Only the payments of one top-spends group, by [spendGroupKey].
  final String? spendKey;

  /// The Compare filters behind the figure a link opens (payee kind, bank,
  /// method, day kind, day part, categories), applied like `periodSummary`.
  final InsightFilters? insight;

  /// Only payments waiting for review (`review=1`): the rows the Home "to
  /// review" pill counts (#121). Set by a link; the linked chip clears it.
  final bool needsReviewOnly;

  /// Only income from these payers ('' for income with no payer): the Received
  /// slice a link opens, grouped as the breakdown groups it.
  final Set<String>? payers;

  /// Only these payments (`ids`): the ones a habit, pattern or Save more card
  /// counted. Part of the link, so the linked chip clears it.
  final Set<int>? ids;

  /// The name of the card [ids] came from, shown on the linked chip.
  final String? title;

  /// The part a chart link set, which the filter pills cannot show or change.
  bool get hasLinkedPart =>
      needsReviewOnly ||
      from != null ||
      to != null ||
      weekday != null ||
      band != null ||
      spendKey != null ||
      insight != null ||
      payers != null ||
      ids != null;

  /// A part that makes the list a slice of the month, so the summary totals
  /// the rows shown instead of the whole month.
  bool get narrowsMonth =>
      hasLinkedPart || category != null || date != DatePreset.any || unsureOnly;

  /// The same filter with the chart-link part cleared.
  TransactionFilter withoutLinkedPart() => TransactionFilter(
    query: query,
    category: category,
    // Beside a category it is a pill's choice; alone it came with the link.
    subcategory: category == null ? null : subcategory,
    direction: direction,
    date: date,
    unsureOnly: unsureOnly,
  );

  /// The same filter over the days [from] to [to] (IST, both included), as
  /// the date picker gives them; they replace the date preset.
  TransactionFilter withDates(DateTime from, DateTime to) => TransactionFilter(
    query: query,
    category: category,
    subcategory: subcategory,
    direction: direction,
    unsureOnly: unsureOnly,
    from: DateTime.utc(from.year, from.month, from.day),
    to: DateTime.utc(to.year, to.month, to.day),
    weekday: weekday,
    band: band,
    spendKey: spendKey,
    insight: insight,
    needsReviewOnly: needsReviewOnly,
    payers: payers,
    ids: ids,
    title: title,
  );

  /// A copy with the given parts changed. [category] and [direction] are
  /// wrapped so a caller can set them to null (All), as is [subcategory].
  /// Another category clears the subcategory, and a date preset replaces picked
  /// days, the mirror of [withDates].
  TransactionFilter copyWith({
    String? query,
    String? Function()? category,
    String? Function()? subcategory,
    Direction? Function()? direction,
    DatePreset? date,
    bool? unsureOnly,
  }) => TransactionFilter(
    query: query ?? this.query,
    category: category == null ? this.category : category(),
    subcategory: subcategory != null
        ? subcategory()
        : category == null || category() == this.category
        ? this.subcategory
        : null,
    direction: direction == null ? this.direction : direction(),
    date: date ?? this.date,
    unsureOnly: unsureOnly ?? this.unsureOnly,
    from: date == null ? from : null,
    to: date == null ? to : null,
    weekday: weekday,
    band: band,
    spendKey: spendKey,
    insight: insight,
    needsReviewOnly: needsReviewOnly,
    payers: payers,
    ids: ids,
    title: title,
  );

  bool get isActive =>
      hasLinkedPart ||
      query.trim().isNotEmpty ||
      category != null ||
      subcategory != null ||
      direction != null ||
      date != DatePreset.any ||
      unsureOnly;
}

/// The ids of an `ids` comma list; null when none parse.
Set<int>? _idsFromQuery(String? raw) {
  final ids = {
    for (final part in (raw ?? '').split(',')) ?int.tryParse(part.trim()),
  };
  return ids.isEmpty ? null : ids;
}

/// The amount as typed into a search box: no rupee sign, commas or spaces.
String _plainAmount(String text) => text.replaceAll(RegExp(r'[₹,\s]'), '');

/// The category a row counts under, as search names it: the income category of
/// a received payment, the category of a spend (held or not). A transfer or a
/// card bill has none.
String? _searchCategory(LedgerEntry e) => switch (e.ledgerClass) {
  LedgerClass.income => e.incomeCategory ?? 'other_income',
  LedgerClass.spend => e.pick,
  LedgerClass.needsReview when e.direction == Direction.debit => e.pick,
  _ => null,
};

bool _matchesQuery(
  LedgerEntry e,
  String query,
  String Function(String category)? categoryName,
  String Function(LedgerEntry entry)? rowText,
) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  if ((e.counterparty ?? '').toLowerCase().contains(q)) return true;
  if ((e.upiId ?? '').toLowerCase().contains(q)) return true;
  if ((e.note ?? '').toLowerCase().contains(q)) return true;
  // The name the row and Top spends show for a known merchant (#121).
  if ((e.merchantName ?? '').toLowerCase().contains(q)) return true;
  // The title and type a row shows, when its payment has no payee.
  if (rowText != null && rowText(e).toLowerCase().contains(q)) return true;
  if (categoryName != null) {
    if (_searchCategory(e) case final category?) {
      if (categoryName(category).toLowerCase().contains(q)) return true;
    }
  }
  final amount = _plainAmount(q);
  // Both amounts a row shows: the share, and what was paid.
  return amount.isNotEmpty &&
      [e.amount, e.paidAmount].any(
        (shown) =>
            _plainAmount(formatRupees(shown, paise: true)).contains(amount),
      );
}

/// The top-spends group [e] belongs to.
String _spendKeyOf(LedgerEntry e) => spendGroupKey(
  merchantId: e.merchantId,
  counterparty: e.counterparty,
  upiId: e.upiId,
);

/// How the group of [filter]'s spend key is named: the merchant's name, else
/// the payee as one of its payments shows it. Null when no entry matches.
String? spendSubject(List<LedgerEntry> entries, TransactionFilter filter) {
  for (final e in entries) {
    if (_spendKeyOf(e) == filter.spendKey) {
      return e.merchantName ?? e.counterparty ?? e.upiId;
    }
  }
  return null;
}

bool _inLinked(LedgerEntry e, TransactionFilter f) {
  if (!f.hasLinkedPart) return true;
  if (f.spendKey != null && _spendKeyOf(e) != f.spendKey) return false;
  if (f.insight != null && !entryMatchesInsightFilters(e, f.insight!)) {
    return false;
  }
  if (f.payers != null && !f.payers!.contains(e.payee ?? '')) return false;
  if (f.ids != null && !f.ids!.contains(e.id)) return false;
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

/// IST midnight of the first of the last seven days, today included.
DateTime _weekStartUtc(DateTime nowUtc) {
  final today = istNow(nowUtc);
  return istDayStartUtc(today.year, today.month, today.day - _weekDays + 1);
}

bool _inDate(LedgerEntry e, DatePreset preset, DateTime nowUtc) {
  final at = e.occurredAt;
  return switch (preset) {
    DatePreset.any => true,
    DatePreset.week => !at.isBefore(_weekStartUtc(nowUtc)),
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

/// Whether [e] belongs under the category chip [category]; always true for
/// null (All). A spend category takes only spend (held or not): transfers,
/// card bills and settled groups carry a category no total counts. The Other income chip also takes every received payment not
/// sorted into another income category, guessed or not (#173).
bool matchesCategory(LedgerEntry e, String? category) => switch (category) {
  null => true,
  'other_income' =>
    e.txnKind == TxnKind.received &&
        (e.incomeCategory == null || e.incomeCategory == 'other_income'),
  _ when kIncomeCategories.contains(category) => e.category == category,
  _ =>
    e.category == category &&
        (e.ledgerClass == LedgerClass.spend ||
            (e.ledgerClass == LedgerClass.needsReview &&
                e.direction == Direction.debit)),
};

/// The entries that pass [filter], in their order. [nowUtc] anchors the date
/// presets, [categoryName] is what a category is called and [rowText] the words
/// a payment's row shows, so a search finds them.
List<LedgerEntry> filterEntries(
  List<LedgerEntry> entries,
  TransactionFilter filter,
  DateTime nowUtc, {
  String Function(String category)? categoryName,
  String Function(LedgerEntry entry)? rowText,
}) => [
  for (final e in entries)
    if (matchesCategory(e, filter.category) &&
        (filter.activeSubcategory == null ||
            filter.activeSubcategory == (e.shownSubcategory ?? '')) &&
        matchesDirection(e, filter.direction) &&
        (!filter.unsureOnly || e.showsUnsure) &&
        (!filter.needsReviewOnly || e.showsNeedsReview) &&
        _inDate(e, filter.date, nowUtc) &&
        _inLinked(e, filter) &&
        _matchesQuery(e, filter.query, categoryName, rowText))
      e,
];

/// Months of history a Free user sees: this one and the two before it.
const freeHistoryMonths = 3;

/// The first instant a Free user can see.
DateTime freeHistoryStartUtc(DateTime nowUtc) =>
    istMonthStartUtc(nowUtc, monthsBack: freeHistoryMonths - 1);
