import '../domain/money.dart';
import '../domain/time.dart';
import '../domain/transaction.dart';
import '../recurring/recurring.dart';
import '../store/database.dart';
import 'salary.dart';
import 'savings_rate.dart';

enum TipKind {
  foodDelivery,
  smallPayments,
  subscription,
  weekendSpend,
  categoryAboveAverage,
  afterSalaryWeek,
  cabsVsMetro,
  lateNight,
}

/// One change the user could make, with the payments it is based on.
final class SavingsTip {
  const SavingsTip({
    required this.kind,
    required this.subject,
    required this.monthlySaving,
    required this.evidenceTxnIds,
    required this.facts,
    this.savingByTxn = const {},
    this.label,
  });

  final TipKind kind;

  /// The payee, category or rule key the tip is about.
  final String subject;

  /// The payee as the ledger names it, where [subject] is a lower-cased key.
  final String? label;

  /// What the user could keep each month.
  final Paise monthlySaving;
  final List<int> evidenceTxnIds;

  /// The figures the tip's text quotes; money in paise, the rest counts.
  final Map<String, int> facts;

  /// [monthlySaving] spread over the evidence by each payment's amount, so
  /// [combinedSaving] can count a payment behind two tips once. A tip with
  /// none overlaps no other.
  final Map<int, int> savingByTxn;

  /// Stable across runs, so a dismissal sticks: `kind:subject`.
  String get id => '${kind.name}:$subject';
}

/// What following all of [tips] would keep a month. A payment behind several
/// of them counts once, at the largest saving any of them puts on it.
Paise combinedSaving(Iterable<SavingsTip> tips) {
  final byTxn = <int, int>{};
  var apart = 0;
  for (final tip in tips) {
    if (tip.savingByTxn.isEmpty) apart += tip.monthlySaving.value;
    for (final MapEntry(:key, :value) in tip.savingByTxn.entries) {
      if (value > (byTxn[key] ?? 0)) byTxn[key] = value;
    }
  }
  return Paise(byTxn.values.fold(apart, (sum, v) => sum + v));
}

final class SavingsReport {
  const SavingsReport({
    required this.tips,
    required this.totalMonthly,
    required this.settled,
    this.savingsRate,
    this.couldReach,
    this.dismissedThisMonth = 0,
  });

  /// Open tips, biggest monthly saving first.
  final List<SavingsTip> tips;

  /// [combinedSaving] of every open tip, Premium ones included (#99), so it
  /// can be less than the tips' own amounts added up.
  final Paise totalMonthly;

  /// Whole percent of last month's income kept; null when income is 0 or the
  /// ledger is not [settled].
  final int? savingsRate;

  /// [savingsRate] if every tip were followed, capped at 100.
  final int? couldReach;

  /// False while the ledger is still being read; then there are no tips.
  final bool settled;

  /// Tips dismissed this IST month: each keeps one of a Free user's open
  /// places until the month ends (#211).
  final int dismissedThisMonth;
}

// Every threshold below is a guess that errs towards saying nothing.

/// Four weeks hold each weekday four times, so a habit shows within them.
const _windowDays = 28;

/// A tip's per-window amount is scaled to a month of this many days.
const _daysPerMonth = 30;

/// Under four weeks of ledger a "habit" may be one busy week.
const _minHistoryDays = 28;

/// "Above its average" needs the window plus three earlier windows.
const _categoryHistoryDays = _windowDays * 4;

/// A tip worth under Rs 100 a month is noise.
const _minTipSaving = 10000;

/// Delivery apps: orders you could cook or collect instead.
const _deliveryMerchants = {
  'swiggy',
  'zomato',
  'eatsure',
  'magicpin',
  'faasos',
  'behrouz',
  'freshmenu',
  'rebelfoods',
  'boxeight',
};

/// Four orders in four weeks is a weekly habit, not a treat.
const _foodMinOrders = 4;

/// Cooking or collecting one order in four is a modest ask.
const _foodCutPercent = 25;

/// Orders from 23:00 to 05:00 IST are late-night; three is a pattern.
const _lateNightStartHour = 23;
const _lateNightEndHour = 5;
const _lateNightMinOrders = 3;

/// Half of late-night orders are cravings the user can skip.
const _lateNightCutPercent = 50;

/// Under Rs 100 counts as a small payment.
const _smallPaymentMax = 10000;

/// Three small payments a week; fewer is just change.
const _smallMinCount = 12;

/// Batching or skipping one small payment in four.
const _smallCutPercent = 25;

/// A subscription is "still active" if paid within a month and a bit.
const subscriptionActiveDays = 35;

/// Only these categories are optional enough to suggest cancelling.
const _subscriptionCategories = {'subscriptions', 'entertainment'};

/// Four weekends in four weeks, with a payment or two each.
const _weekendMinCount = 6;

/// The window holds exactly this many weekend days and weekdays.
const _weekendDays = 8;
const _weekdayDays = 20;

/// A weekend day must cost 1.5 times a weekday before it is a habit.
const _weekendRatioPercent = 150;

/// Bringing weekend extras down by a quarter is realistic.
const _weekendCutPercent = 25;

/// A category is "above average" at 1.25 times its three earlier windows.
const _categoryRatioPercent = 125;

/// Under three payments a category total is one big purchase.
const _categoryMinCount = 3;

/// Going half way back to the usual is realistic.
const _categoryCutPercent = 50;

/// Fixed or necessary spend is never a tip.
const _fixedCategories = {
  'rent',
  'utilities',
  'investments',
  'health',
  'personal_transfer',
  'phone_internet',
  'education',
  'household_help',
  'donations',
  'insurance',
  'loan_emi',
  'taxes_fees',
};

/// Two salaries show a pattern; one could be luck.
const _afterSalaryMinCycles = 2;

/// Only the latest three salaries; older ones may not reflect now.
const _afterSalaryCyclesUsed = 3;

/// Week one must cost 1.5 times a later week.
const _afterSalaryRatioPercent = 150;

/// Spreading a quarter of the first-week excess over the month.
const _afterSalaryCutPercent = 25;

/// Cab apps.
const _cabMerchants = {
  'uber',
  'ola',
  'rapido',
  'namma_yatri',
  'meru',
  'indrive',
};

/// Metro cards and apps.
const _metroMerchants = {
  'dmrc',
  'bmrcl',
  'chennai_metro',
  'mumbai_metro',
  'hyd_metro',
  'kochi_metro',
};

/// Four cab rides in four weeks, and a metro ride to prove it works.
const _cabMinRides = 4;
const _metroMinRides = 2;

/// Taking the metro for one cab ride in four.
const _cabSwapPercent = 25;

const _istShift = Duration(hours: 5, minutes: 30);

/// Ranks the tips the last four weeks of the ledger support. Delivery, cab,
/// metro and subscription payments are left out of the general rules. The
/// general rules still share payments; [combinedSaving] counts those once.
SavingsReport buildSavingsReport({
  required List<(TxnRow, ClassRow?)> rows,
  required Set<int> excluded,
  required List<RecurringPayment> recurring,
  required Map<String, DateTime> dismissed,
  required DateTime nowUtc,
  required bool settled,
  Map<int, ScanRow> scans = const {},
}) {
  if (!settled) {
    return const SavingsReport(
      tips: [],
      totalMonthly: Paise(0),
      settled: false,
    );
  }
  final spend = spendRowsOf(rows, excluded, scans);
  final tips = <SavingsTip>[];
  if (_historyDays(rows, nowUtc) >= _minHistoryDays) {
    final subs = _activeSubscriptions(recurring, spend, nowUtc);
    final pool = [
      for (final r in spend)
        if (!_fixedCategories.contains(r.category) && !_isClaimed(r, subs)) r,
    ];
    final window = [
      for (final r in pool)
        if (_inWindow(r, nowUtc, 0)) r,
    ];
    tips
      ..addAll(_subscriptionTips(subs, spend))
      ..addAll(_deliveryTips(spend, nowUtc))
      ..addAll(_cabTips(spend, nowUtc))
      ..addAll(_smallTips(window))
      ..addAll(_weekendTips(window))
      ..addAll(_afterSalaryTips(rows, excluded, pool, nowUtc));
    if (_historyDays(rows, nowUtc) >= _categoryHistoryDays) {
      tips.addAll(_categoryTips(pool, nowUtc));
    }
  }
  final open = [
    for (final t in tips)
      if (!dismissed.containsKey(t.id)) t,
  ]..sort((a, b) => b.monthlySaving.value.compareTo(a.monthlySaving.value));
  final total = combinedSaving(open);
  final (rate, reach) = _rates(spend, rows, excluded, total, nowUtc);
  final ist = nowUtc.toUtc().add(_istShift);
  final monthStart = istMonthRangeUtc(ist.year, ist.month).fromUtc;
  return SavingsReport(
    dismissedThisMonth: dismissed.values
        .where((at) => !at.isBefore(monthStart))
        .length,
    tips: open,
    totalMonthly: total,
    savingsRate: rate,
    couldReach: reach,
    settled: true,
  );
}

/// Days from the oldest row of any class to [now]; 0 for an empty ledger.
int _historyDays(List<(TxnRow, ClassRow?)> rows, DateTime now) {
  if (rows.isEmpty) return 0;
  final first = rows
      .map((r) => r.$1.occurredAt.toUtc())
      .reduce((a, b) => a.isBefore(b) ? a : b);
  return now.difference(first).inDays;
}

/// A row that has its own rule (delivery, cab, metro, subscription).
bool _isClaimed(SpendRow r, Map<String, RecurringPayment> subs) =>
    _deliveryMerchants.contains(r.merchantId) ||
    _cabMerchants.contains(r.merchantId) ||
    _metroMerchants.contains(r.merchantId) ||
    subs.containsKey(r.key);

/// Window [back] counts 28-day windows back from [now]; 0 is the latest.
/// A window holds its end and not its start, so windows do not overlap.
bool _inWindow(SpendRow r, DateTime now, int back) {
  final to = now.subtract(Duration(days: _windowDays * back));
  final from = to.subtract(const Duration(days: _windowDays));
  return r.at.isAfter(from) && !r.at.isAfter(to);
}

int _monthly(int windowPaise) => windowPaise * _daysPerMonth ~/ _windowDays;

int _percent(int value, int percent) => value * percent ~/ 100;

int _sum(Iterable<SpendRow> rows) => rows.fold(0, (s, r) => s + r.paise);

SavingsTip? _tip(
  TipKind kind,
  String subject,
  int monthlySavingPaise,
  Iterable<SpendRow> evidence,
  Map<String, int> facts, {
  String? label,
}) {
  if (monthlySavingPaise < _minTipSaving) return null;
  final whole = _sum(evidence);
  var seen = 0;
  final byTxn = <int, int>{};
  for (final r in evidence) {
    final before = monthlySavingPaise * seen ~/ whole;
    seen += r.paise;
    byTxn[r.id] = monthlySavingPaise * seen ~/ whole - before;
  }
  return SavingsTip(
    savingByTxn: byTxn,
    kind: kind,
    subject: subject,
    label: label,
    monthlySaving: Paise(monthlySavingPaise),
    evidenceTxnIds: [for (final r in evidence) r.id],
    facts: facts,
  );
}

/// Recurring payments to optional categories, paid recently, by payee key.
/// Reuses [detectRecurring] through [recurring].
Map<String, RecurringPayment> _activeSubscriptions(
  List<RecurringPayment> recurring,
  List<SpendRow> spend,
  DateTime now,
) {
  final byId = {for (final s in spend) s.id: s};
  final active = <String, RecurringPayment>{};
  for (final r in recurring) {
    if (now.difference(r.lastSeen).inDays > subscriptionActiveDays) continue;
    final counted = _counted(r, byId);
    if (counted.isEmpty) continue;
    if (_subscriptionCategories.contains(counted.reduce(_later).category)) {
      active[r.key] = r;
    }
  }
  return active;
}

/// The payments [r] counts that are still spend (not excluded).
List<SpendRow> _counted(RecurringPayment r, Map<int, SpendRow> byId) => [
  for (final id in r.txnIds) ?byId[id],
];

SpendRow _later(SpendRow a, SpendRow b) => a.at.isAfter(b.at) ? a : b;

/// The evidence is the payments "seen in N months" counts, newest first.
Iterable<SavingsTip> _subscriptionTips(
  Map<String, RecurringPayment> subs,
  List<SpendRow> spend,
) {
  final byId = {for (final s in spend) s.id: s};
  return [
    for (final r in subs.values)
      ?_tip(
        TipKind.subscription,
        r.upiId?.toLowerCase() ?? r.payee.toLowerCase(),
        r.amount.value,
        _counted(r, byId)..sort((a, b) => b.at.compareTo(a.at)),
        {'amountPaise': r.amount.value, 'months': r.months},
        label: r.merchantName ?? r.name,
      ),
  ];
}

bool _isLateNight(DateTime at) {
  final hour = at.add(_istShift).hour;
  return hour >= _lateNightStartHour || hour < _lateNightEndHour;
}

Iterable<SavingsTip> _deliveryTips(List<SpendRow> spend, DateTime now) {
  final orders = [
    for (final r in spend)
      if (_deliveryMerchants.contains(r.merchantId) && _inWindow(r, now, 0)) r,
  ];
  final late = orders.where((r) => _isLateNight(r.at)).toList();
  final day = orders.where((r) => !_isLateNight(r.at)).toList();
  return [
    if (day.length >= _foodMinOrders)
      ?_tip(
        TipKind.foodDelivery,
        'delivery',
        _monthly(_percent(_sum(day), _foodCutPercent)),
        day,
        {'count': day.length, 'totalPaise': _sum(day)},
      ),
    if (late.length >= _lateNightMinOrders)
      ?_tip(
        TipKind.lateNight,
        'delivery',
        _monthly(_percent(_sum(late), _lateNightCutPercent)),
        late,
        {'count': late.length, 'totalPaise': _sum(late)},
      ),
  ];
}

Iterable<SavingsTip> _cabTips(List<SpendRow> spend, DateTime now) {
  final cabs = [
    for (final r in spend)
      if (_cabMerchants.contains(r.merchantId) && _inWindow(r, now, 0)) r,
  ];
  final metros = [
    for (final r in spend)
      if (_metroMerchants.contains(r.merchantId) && _inWindow(r, now, 0)) r,
  ];
  if (cabs.length < _cabMinRides || metros.length < _metroMinRides) {
    return const [];
  }
  final cabFare = _sum(cabs) ~/ cabs.length;
  final metroFare = _sum(metros) ~/ metros.length;
  // A negative figure (metro dearer than a cab) is dropped by _tip.
  final swapped = _percent(
    (cabFare - metroFare) * cabs.length,
    _cabSwapPercent,
  );
  return [
    ?_tip(
      TipKind.cabsVsMetro,
      'transport',
      _monthly(swapped),
      [...cabs, ...metros],
      {
        'cabCount': cabs.length,
        'cabFarePaise': cabFare,
        'metroCount': metros.length,
        'metroFarePaise': metroFare,
      },
    ),
  ];
}

Iterable<SavingsTip> _smallTips(List<SpendRow> window) {
  final small = [
    for (final r in window)
      if (r.paise < _smallPaymentMax) r,
  ];
  if (small.length < _smallMinCount) return const [];
  return [
    ?_tip(
      TipKind.smallPayments,
      'under100',
      _monthly(_percent(_sum(small), _smallCutPercent)),
      small,
      {'count': small.length, 'totalPaise': _sum(small)},
    ),
  ];
}

Iterable<SavingsTip> _weekendTips(List<SpendRow> window) {
  final weekend = [
    for (final r in window)
      if (r.at.add(_istShift).weekday >= DateTime.saturday) r,
  ];
  if (weekend.length < _weekendMinCount) return const [];
  final weekendTotal = _sum(weekend);
  final weekdayTotal = _sum(window) - weekendTotal;
  // Per-day cost compared without division: weekend / 8 days against
  // weekday / 20 days times the ratio.
  if (weekendTotal * _weekdayDays * 100 <
      weekdayTotal * _weekendDays * _weekendRatioPercent) {
    return const [];
  }
  final excess = weekendTotal - weekdayTotal * _weekendDays ~/ _weekdayDays;
  return [
    ?_tip(
      TipKind.weekendSpend,
      'weekend',
      _monthly(_percent(excess, _weekendCutPercent)),
      weekend,
      {'weekendPaise': weekendTotal, 'weekdayPaise': weekdayTotal},
    ),
  ];
}

Iterable<SavingsTip> _categoryTips(List<SpendRow> pool, DateTime now) {
  final byCategory = <String, List<SpendRow>>{};
  for (final r in pool) {
    byCategory.putIfAbsent(r.category, () => []).add(r);
  }
  final tips = <SavingsTip>[];
  for (final MapEntry(:key, :value) in byCategory.entries) {
    final latest = [
      for (final r in value)
        if (_inWindow(r, now, 0)) r,
    ];
    final earlier = _sum(
      value.where(
        (r) =>
            _inWindow(r, now, 1) ||
            _inWindow(r, now, 2) ||
            _inWindow(r, now, 3),
      ),
    );
    final average = earlier ~/ 3;
    final total = _sum(latest);
    if (latest.length < _categoryMinCount || average == 0) continue;
    if (total * 100 < average * _categoryRatioPercent) continue;
    final tip = _tip(
      TipKind.categoryAboveAverage,
      key,
      _monthly(_percent(total - average, _categoryCutPercent)),
      latest,
      {'totalPaise': total, 'averagePaise': average, 'count': latest.length},
    );
    if (tip != null) tips.add(tip);
  }
  return tips;
}

Iterable<SavingsTip> _afterSalaryTips(
  List<(TxnRow, ClassRow?)> rows,
  Set<int> excluded,
  List<SpendRow> pool,
  DateTime now,
) {
  final cycles = findSalaryCycles(rows, excluded, now);
  if (cycles.length < _afterSalaryMinCycles) return const [];
  final used = cycles.reversed.take(_afterSalaryCyclesUsed).toList();
  var firstWeek = 0;
  var laterWeeks = 0;
  final evidence = <SpendRow>{};
  for (final cycle in used) {
    final weeks = weekSpendAfter(cycle.creditedAt, pool);
    firstWeek += weeks.first.value;
    laterWeeks += weeks.skip(1).fold(0, (s, w) => s + w.value);
    evidence.addAll(pool.where((r) => _inFirstWeek(r, cycle.creditedAt)));
  }
  const laterCount = salaryWeeks - 1;
  // Average first week against average later week, without division.
  if (firstWeek * laterCount * 100 < laterWeeks * _afterSalaryRatioPercent) {
    return const [];
  }
  final n = used.length;
  final firstAverage = firstWeek ~/ n;
  final laterAverage = laterWeeks ~/ (n * laterCount);
  return [
    ?_tip(
      TipKind.afterSalaryWeek,
      'salaryWeek',
      _percent(firstAverage - laterAverage, _afterSalaryCutPercent),
      evidence,
      {
        'cycles': n,
        'firstWeekPaise': firstAverage,
        'laterWeekPaise': laterAverage,
      },
    ),
  ];
}

/// The first week after a salary: 7 IST calendar days from the credit day,
/// as the Your habits card counts it.
bool _inFirstWeek(SpendRow r, DateTime credited) {
  final days = istDaysFrom(credited, r.at);
  return days >= 0 && days < weekDays;
}

/// Savings rate of the last complete IST month, and the rate if every tip
/// were followed. Null when that month had no income.
(int?, int?) _rates(
  List<SpendRow> spend,
  List<(TxnRow, ClassRow?)> rows,
  Set<int> excluded,
  Paise total,
  DateTime now,
) {
  final range = lastCompleteIstMonth(now);
  bool inRange(DateTime at) =>
      !at.isBefore(range.fromUtc) && at.isBefore(range.toUtc);
  var income = 0;
  for (final (txn, cls) in rows) {
    if (effectiveClassOf(txn, cls) == LedgerClass.income &&
        !excluded.contains(txn.id) &&
        inRange(txn.occurredAt.toUtc())) {
      income += effectiveAmountOf(txn, cls);
    }
  }
  final kept = income - _sum(spend.where((r) => inRange(r.at)));
  final reach = savingsPercentOf(kept + total.value, income);
  return reach == null
      ? (null, null)
      : (savingsPercentOf(kept, income), reach > 100 ? 100 : reach);
}
