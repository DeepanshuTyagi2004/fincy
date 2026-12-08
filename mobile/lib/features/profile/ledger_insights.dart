import 'package:fincy_engine/fincy_engine.dart';

import '../../app/format.dart';

/// The label under the user's name, worked out on the phone from the ledger
/// (spec §4.1: no ledger data leaves the device).
enum MoneyPersonality {
  gettingStarted,
  steadySaver,
  balanced,
  tightMonth,
  overspender,
}

/// Fewest payments in the last 30 days before a label is given.
const int personalityMinPayments = 5;

/// Savings rate (income minus spend, over income) at or above which the user
/// is a steady saver, and at or above which they are balanced.
const double steadySaverRate = .3;
const double balancedRate = .1;

/// Days the personality and savings rate look back.
const int personalityWindowDays = 30;
const Duration _window = Duration(days: personalityWindowDays);

/// Savings rate over the 30 days before [now], in percent (rounded), or null
/// when there is no income to compare with.
int? savingsPercent(List<LedgerEntry> entries, DateTime now) {
  final from = now.subtract(_window);
  var spend = 0;
  var income = 0;
  for (final e in entries) {
    if (e.occurredAt.isBefore(from) || e.occurredAt.isAfter(now)) continue;
    if (e.ledgerClass == LedgerClass.spend) spend += e.amount.value;
    if (e.ledgerClass == LedgerClass.income) income += e.amount.value;
  }
  if (income <= 0) return null;
  return ((income - spend) * 100 / income).round();
}

MoneyPersonality moneyPersonality(List<LedgerEntry> entries, DateTime now) {
  final from = now.subtract(_window);
  final recent = entries
      .where((e) => !e.occurredAt.isBefore(from) && !e.occurredAt.isAfter(now))
      .length;
  final percent = savingsPercent(entries, now);
  if (recent < personalityMinPayments || percent == null) {
    return MoneyPersonality.gettingStarted;
  }
  final rate = percent / 100;
  if (rate >= steadySaverRate) return MoneyPersonality.steadySaver;
  if (rate >= balancedRate) return MoneyPersonality.balanced;
  if (rate >= 0) return MoneyPersonality.tightMonth;
  return MoneyPersonality.overspender;
}

/// Spend in the IST month holding [now], in paise.
int monthSpend(List<LedgerEntry> entries, DateTime now) {
  final today = istNow(now);
  var total = 0;
  for (final e in entries) {
    if (e.ledgerClass != LedgerClass.spend) continue;
    final at = istNow(e.occurredAt);
    if (at.year == today.year && at.month == today.month) {
      total += e.amount.value;
    }
  }
  return total;
}

/// Payments tracked and the IST months they span (first to last, inclusive).
({int payments, int months}) trackedStats(List<LedgerEntry> entries) {
  if (entries.isEmpty) return (payments: 0, months: 0);
  var first = istNow(entries.first.occurredAt);
  var last = first;
  for (final e in entries) {
    final at = istNow(e.occurredAt);
    if (at.isBefore(first)) first = at;
    if (at.isAfter(last)) last = at;
  }
  return (
    payments: entries.length,
    months: (last.year - first.year) * 12 + last.month - first.month + 1,
  );
}

/// One bank account seen in the ledger.
typedef BankAccount = ({String bank, String? last4, int payments});

/// Accounts by bank and last digits, busiest first. Masks of one account that
/// differ in length (`773` and `2773`) are one account, like the engine's
/// `sameAccount`; the longer mask is shown.
List<BankAccount> bankAccounts(List<LedgerEntry> entries) {
  final groups = <({String bank, String? last4, int payments})>[];
  for (final e in entries) {
    final at = groups.indexWhere(
      (g) =>
          g.bank == e.bank &&
          (g.last4 == e.accountLast4 || sameAccount(g.last4, e.accountLast4)),
    );
    if (at < 0) {
      groups.add((bank: e.bank, last4: e.accountLast4, payments: 1));
      continue;
    }
    final g = groups[at];
    final mask = e.accountLast4;
    groups[at] = (
      bank: g.bank,
      last4: mask != null && mask.length > (g.last4?.length ?? 0)
          ? mask
          : g.last4,
      payments: g.payments + 1,
    );
  }
  return groups..sort((a, b) => b.payments.compareTo(a.payments));
}

enum DayState { future, untracked, under, over }

/// One month column of the year grid.
typedef MonthDays = ({int year, int month, List<DayState> days});

/// The year page's data.
typedef YearData = ({
  int underDays,
  int trackedDays,
  int bestMonth,
  int bestMonthUnder,
  int longestStreak,
  List<MonthDays> months,
});

/// Months shown on the year page, ending with the current one.
const int yearMonths = 7;

/// A day is "under" when its spend stays within an even share of the overall
/// monthly budget. Days before the first payment are untracked, days after
/// [now] are future.
YearData yearData(
  List<LedgerEntry> entries,
  int monthlyBudgetPaise,
  DateTime now,
) {
  final today = istNow(now);
  final spendByDay = <DateTime, int>{};
  DateTime? firstDay;
  for (final e in entries) {
    final at = istNow(e.occurredAt);
    final day = DateTime.utc(at.year, at.month, at.day);
    if (firstDay == null || day.isBefore(firstDay)) firstDay = day;
    if (e.ledgerClass == LedgerClass.spend) {
      spendByDay[day] = (spendByDay[day] ?? 0) + e.amount.value;
    }
  }
  final todayDay = DateTime.utc(today.year, today.month, today.day);
  final months = <MonthDays>[];
  var underDays = 0;
  var trackedDays = 0;
  var bestMonth = today.month;
  var bestMonthUnder = -1;
  var streak = 0;
  var longest = 0;
  for (var i = yearMonths - 1; i >= 0; i--) {
    final first = DateTime.utc(today.year, today.month - i);
    final length = DateTime.utc(first.year, first.month + 1, 0).day;
    final share = monthlyBudgetPaise ~/ length;
    var monthUnder = 0;
    final days = <DayState>[];
    for (var d = 1; d <= length; d++) {
      final day = DateTime.utc(first.year, first.month, d);
      if (day.isAfter(todayDay)) {
        days.add(DayState.future);
      } else if (firstDay == null || day.isBefore(firstDay)) {
        days.add(DayState.untracked);
      } else {
        trackedDays++;
        if ((spendByDay[day] ?? 0) <= share) {
          days.add(DayState.under);
          monthUnder++;
          streak++;
          if (streak > longest) longest = streak;
        } else {
          days.add(DayState.over);
          streak = 0;
        }
      }
    }
    underDays += monthUnder;
    if (monthUnder > bestMonthUnder) {
      bestMonthUnder = monthUnder;
      bestMonth = first.month;
    }
    months.add((year: first.year, month: first.month, days: days));
  }
  return (
    underDays: underDays,
    trackedDays: trackedDays,
    bestMonth: bestMonth,
    bestMonthUnder: bestMonthUnder,
    longestStreak: longest,
    months: months,
  );
}

enum Milestone {
  tracked30,
  tracked90,
  payments100,
  payments500,
  firstRule,
  invite,
}

typedef MilestoneState = ({Milestone milestone, int value, int target});

extension MilestoneProgress on MilestoneState {
  bool get done => value >= target;
  bool get started => value > 0;
}

/// Progress on each milestone from the ledger, the rules and the referral.
/// [joined] is null while the referral count is unknown (loading or the
/// backend unreachable): the invite milestone is then left out, never shown
/// as not done.
List<MilestoneState> milestones({
  required List<LedgerEntry> entries,
  required int ruleCount,
  required int? joined,
  required DateTime now,
}) {
  var days = 0;
  for (final e in entries) {
    final d = now.difference(e.occurredAt).inDays;
    if (d > days) days = d;
  }
  final n = entries.length;
  return [
    (milestone: Milestone.tracked30, value: days, target: 30),
    (milestone: Milestone.tracked90, value: days, target: 90),
    (milestone: Milestone.payments100, value: n, target: 100),
    (milestone: Milestone.payments500, value: n, target: 500),
    (milestone: Milestone.firstRule, value: ruleCount, target: 1),
    if (joined != null) (milestone: Milestone.invite, value: joined, target: 1),
  ];
}
