import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../rules/rules.dart' show RuleResolver, defaultCategory;
import '../store/database.dart';

const Duration _istOffset = Duration(hours: 5, minutes: 30);

/// Who was paid. A merchant directory hit is a shop, anything else a person
/// (until a person-or-shop classifier exists).
enum PayeeKind { person, shop }

enum DayKind { weekday, weekend }

/// IST time of day: morning 06-12, afternoon 12-18, evening 18-24, night 00-06.
enum DayPart { morning, afternoon, evening, night }

/// Narrows a period query. A null field matches everything; a row that lacks
/// a value for a set field does not match.
final class InsightFilters {
  const InsightFilters({
    this.categories,
    this.payeeKind,
    this.bank,
    this.accountLast4,
    this.method,
    this.dayKind,
    this.dayPart,
  });

  final Set<String>? categories;
  final PayeeKind? payeeKind;
  final String? bank;
  final String? accountLast4;
  final PaymentMethod? method;
  final DayKind? dayKind;
  final DayPart? dayPart;
}

/// Totals for one range. [byDay] has one entry per IST day in the range.
final class PeriodSummary {
  const PeriodSummary({
    required this.spend,
    required this.income,
    required this.count,
    required this.byCategory,
    required this.byDay,
    required this.settled,
  });

  final Paise spend;
  final Paise income;

  /// Spend and income rows counted.
  final int count;
  final Map<String, Paise> byCategory;
  final List<Paise> byDay;

  /// Same meaning as `MonthSummary.settled`.
  final bool settled;
}

/// Two periods side by side. [categoryDeltas] is `a - b` per category (signed
/// paise) over the categories of either side.
final class Comparison {
  const Comparison({
    required this.a,
    required this.b,
    required this.categoryDeltas,
  });

  final PeriodSummary a;
  final PeriodSummary b;
  final Map<String, Paise> categoryDeltas;
}

/// Spend grouped by merchant, else by payee.
final class TopSpend {
  const TopSpend({
    required this.payee,
    required this.merchantName,
    required this.category,
    required this.total,
    required this.count,
    required this.latestTxnId,
    this.merchantId,
    this.merchantColor,
  });

  final String payee;
  final String? merchantName;

  /// The merchant's id and brand colour (ARGB), for its logo and tile.
  final String? merchantId;
  final int? merchantColor;
  final String category;
  final Paise total;
  final int count;
  final int latestTxnId;

  /// What this group is keyed by; [spendGroupKey] of its payments.
  String get key => spendGroupKey(merchantId: merchantId, counterparty: payee);
}

/// The key top spends groups a spend by: the merchant id, else the payee
/// (name, else UPI id, else "Unknown") trimmed and lower-cased. A ledger
/// filter uses the same key to find a group's own payments.
String spendGroupKey({
  String? merchantId,
  String? counterparty,
  String? upiId,
}) => merchantId != null
    ? 'm:$merchantId'
    : 'p:${(counterparty ?? upiId ?? 'Unknown').trim().toLowerCase()}';

/// The payee name and UPI id [txn] shows: its own, else the matched scan's
/// (a scan names the payee when the message did not).
({String? counterparty, String? upiId}) payeeOf(TxnRow txn, ScanRow? scan) =>
    (counterparty: txn.counterparty ?? scan?.pn, upiId: txn.upiId ?? scan?.pa);

/// A stored row with its classification, as read by the period queries.
typedef PeriodRow = (TxnRow, ClassRow?);

DateTime _ist(DateTime utc) => utc.toUtc().add(_istOffset);

bool _matches(TxnRow txn, ClassRow? cls, String category, InsightFilters? f) {
  if (f == null) return true;
  if (f.categories != null && !f.categories!.contains(category)) return false;
  if (f.payeeKind != null) {
    final kind = cls?.merchantId == null ? PayeeKind.person : PayeeKind.shop;
    if (kind != f.payeeKind) return false;
  }
  if (f.bank != null && txn.bank != f.bank) return false;
  if (f.accountLast4 != null && txn.accountLast4 != f.accountLast4) {
    return false;
  }
  if (f.method != null && txn.method != f.method!.name) return false;
  final ist = _ist(txn.occurredAt);
  if (f.dayKind != null) {
    final weekend = ist.weekday >= DateTime.saturday;
    if (weekend != (f.dayKind == DayKind.weekend)) return false;
  }
  if (f.dayPart != null && _partOf(ist.hour) != f.dayPart) return false;
  return true;
}

DayPart _partOf(int hour) => hour < 6
    ? DayPart.night
    : hour < 12
    ? DayPart.morning
    : hour < 18
    ? DayPart.afternoon
    : DayPart.evening;

/// The effective class of a row, or null when the user excluded it.
LedgerClass? _countedClass(TxnRow txn, ClassRow? cls, Set<int> excluded) =>
    excluded.contains(txn.id) ? null : effectiveClassOf(txn, cls);

/// Folds [rows] into a summary. [rows] are already inside [fromUtc]..[toUtc].
PeriodSummary summarizePeriod(
  List<PeriodRow> rows,
  DateTime fromUtc,
  DateTime toUtc, {
  required Set<int> excluded,
  required bool settled,
  required RuleResolver resolver,
  InsightFilters? filters,
}) {
  final first = _ist(fromUtc);
  final firstDay = DateTime.utc(first.year, first.month, first.day);
  final last = _ist(toUtc.subtract(const Duration(microseconds: 1)));
  final lastDay = DateTime.utc(last.year, last.month, last.day);
  final days = lastDay.difference(firstDay).inDays + 1;
  final byDay = List<int>.filled(days, 0);
  final byCategory = <String, int>{};
  var spend = 0;
  var income = 0;
  var count = 0;
  for (final (txn, cls) in rows) {
    final ledgerClass = _countedClass(txn, cls, excluded);
    if (ledgerClass != LedgerClass.spend && ledgerClass != LedgerClass.income) {
      continue;
    }
    final category = resolver.categoryOfRow(txn, cls);
    if (!_matches(txn, cls, category, filters)) continue;
    count++;
    final amount = effectiveAmountOf(txn, cls);
    if (ledgerClass == LedgerClass.income) {
      income += amount;
      continue;
    }
    spend += amount;
    byCategory[category] = (byCategory[category] ?? 0) + amount;
    final wall = _ist(txn.occurredAt);
    final index = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
    ).difference(firstDay).inDays;
    byDay[index] += amount;
  }
  return PeriodSummary(
    spend: Paise(spend),
    income: Paise(income),
    count: count,
    byCategory: {for (final e in byCategory.entries) e.key: Paise(e.value)},
    byDay: [for (final v in byDay) Paise(v)],
    settled: settled,
  );
}

/// [a] against [b], with the signed per-category difference.
Comparison compareSummaries(PeriodSummary a, PeriodSummary b) {
  final categories = {...a.byCategory.keys, ...b.byCategory.keys};
  return Comparison(
    a: a,
    b: b,
    categoryDeltas: {
      for (final c in categories)
        c: Paise((a.byCategory[c]?.value ?? 0) - (b.byCategory[c]?.value ?? 0)),
    },
  );
}

/// Spend rows grouped by merchant id, else by payee (UPI id when the message
/// has no name), largest total first. [scans] (by transaction id) name a
/// payee the message did not, as the ledger entries do.
List<TopSpend> summarizeTopSpends(
  List<PeriodRow> rows, {
  required Set<int> excluded,
  required Map<int, ScanRow> scans,
  required Set<int> cashPartIds,
  required RuleResolver resolver,
  required String? Function(String merchantId) merchantName,
  required int? Function(String merchantId) merchantColor,
  required int limit,
}) {
  final groups = <String, _Group>{};
  for (final (txn, cls) in rows) {
    if (_countedClass(txn, cls, excluded) != LedgerClass.spend) continue;
    final (:counterparty, :upiId) = payeeOf(txn, scans[txn.id]);
    final merchantId = cls?.merchantId;
    final key = spendGroupKey(
      merchantId: merchantId,
      counterparty: counterparty,
      upiId: upiId,
    );
    groups
        .putIfAbsent(key, () => _Group(merchantId))
        .add(
          txn,
          cls,
          counterparty ?? upiId ?? 'Unknown',
          resolver,
          cashPart: cashPartIds.contains(txn.id),
        );
  }
  final sorted = groups.values.toList()
    ..sort((x, y) {
      final byTotal = y.total.compareTo(x.total);
      if (byTotal != 0) return byTotal;
      final byCount = y.count.compareTo(x.count);
      return byCount != 0 ? byCount : x.payee.compareTo(y.payee);
    });
  return [
    for (final g in sorted.take(limit))
      TopSpend(
        payee: g.payee,
        merchantName: g.merchantId == null ? null : merchantName(g.merchantId!),
        category: g.category,
        total: Paise(g.total),
        count: g.count,
        latestTxnId: g.latestId,
        merchantId: g.merchantId,
        merchantColor: g.merchantId == null
            ? null
            : merchantColor(g.merchantId!),
      ),
  ];
}

final class _Group {
  _Group(this.merchantId);

  final String? merchantId;
  int total = 0;
  int count = 0;
  int latestId = 0;
  String payee = '';
  String category = defaultCategory;
  DateTime? _latest;

  /// A [cashPart] (#203) adds to the total of its payment, but is not another
  /// payment and is never the one a tap opens.
  void add(
    TxnRow txn,
    ClassRow? cls,
    String name,
    RuleResolver resolver, {
    required bool cashPart,
  }) {
    total += effectiveAmountOf(txn, cls);
    if (cashPart) return;
    count++;
    final at = txn.occurredAt;
    final newer =
        _latest == null ||
        at.isAfter(_latest!) ||
        (at.isAtSameMomentAs(_latest!) && txn.id > latestId);
    if (newer) {
      _latest = at;
      latestId = txn.id;
      payee = name;
      category = resolver.categoryOfRow(txn, cls);
    }
  }
}

/// 7 rows (Mon..Sun) by 12 two-hour bands from 06:00 IST; the last band is
/// 04:00-06:00. Spend only.
List<List<Paise>> summarizeHeatmap(
  List<PeriodRow> rows, {
  required Set<int> excluded,
}) {
  final cells = List.generate(7, (_) => List<int>.filled(12, 0));
  for (final (txn, cls) in rows) {
    if (_countedClass(txn, cls, excluded) != LedgerClass.spend) continue;
    final wall = _ist(txn.occurredAt);
    final band = ((wall.hour - 6) % 24) ~/ 2;
    cells[wall.weekday - 1][band] += effectiveAmountOf(txn, cls);
  }
  return [
    for (final row in cells) [for (final v in row) Paise(v)],
  ];
}

/// Spend per IST day, keyed by that day's first instant (IST midnight as a UTC
/// instant). Days with no spend are absent. Effective spend rows only.
Map<DateTime, Paise> summarizeDailySpend(
  List<PeriodRow> rows, {
  required Set<int> excluded,
}) {
  final days = <DateTime, int>{};
  for (final (txn, cls) in rows) {
    if (_countedClass(txn, cls, excluded) != LedgerClass.spend) continue;
    final wall = _ist(txn.occurredAt);
    final key = DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
    ).subtract(_istOffset);
    days[key] = (days[key] ?? 0) + effectiveAmountOf(txn, cls);
  }
  return {for (final e in days.entries) e.key: Paise(e.value)};
}

/// Day 1 to today's day of the previous IST month, for "same days last
/// month". Today's day is clamped to the length of that month (31st vs 30).
({DateTime fromUtc, DateTime toUtc}) sameDaysLastMonth(DateTime nowUtc) {
  final now = _ist(nowUtc);
  final previous = DateTime.utc(now.year, now.month - 1);
  final length = DateTime.utc(previous.year, previous.month + 1, 0).day;
  final lastDay = now.day < length ? now.day : length;
  return (
    fromUtc: istMonthRangeUtc(previous.year, previous.month).fromUtc,
    toUtc: istToUtc(
      year: previous.year,
      month: previous.month,
      day: lastDay + 1,
      hour: 0,
      minute: 0,
      second: 0,
    ),
  );
}
