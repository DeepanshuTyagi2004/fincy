import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';

final now = DateTime.utc(2026, 12, 10, 6);

List<LedgerEntry> _month({
  required int income,
  required int spend,
  int n = 5,
}) => [
  entry(
    id: 100,
    paise: income,
    direction: Direction.credit,
    at: DateTime.utc(2026, 11, 1, 6),
  ),
  for (var i = 0; i < n - 1; i++)
    entry(
      id: i + 1,
      paise: spend ~/ (n - 1),
      at: DateTime.utc(2026, 11, 2 + i, 6),
    ),
];

void main() {
  group('money personality', () {
    test('too few payments or no income: getting started', () {
      expect(moneyPersonality(const [], now), MoneyPersonality.gettingStarted);
      expect(
        moneyPersonality([entry(at: DateTime.utc(2026, 11, 2))], now),
        MoneyPersonality.gettingStarted,
      );
      final noIncome = [
        for (var i = 0; i < 6; i++) entry(id: i, at: DateTime.utc(2026, 11, 2)),
      ];
      expect(moneyPersonality(noIncome, now), MoneyPersonality.gettingStarted);
      expect(savingsPercent(noIncome, now), isNull);
    });

    test('bands by savings rate', () {
      expect(
        moneyPersonality(_month(income: 100000, spend: 40000), now),
        MoneyPersonality.steadySaver,
      );
      expect(
        moneyPersonality(_month(income: 100000, spend: 80000), now),
        MoneyPersonality.balanced,
      );
      expect(
        moneyPersonality(_month(income: 100000, spend: 96000), now),
        MoneyPersonality.tightMonth,
      );
      expect(
        moneyPersonality(_month(income: 100000, spend: 140000), now),
        MoneyPersonality.overspender,
      );
      expect(savingsPercent(_month(income: 100000, spend: 40000), now), 60);
    });

    test('looks at the last complete month only', () {
      final list = [
        ..._month(income: 100000, spend: 40000),
        entry(id: 50, paise: 9999999, at: DateTime.utc(2026, 10, 1)),
        entry(id: 51, paise: 9999999, at: DateTime.utc(2026, 12, 5)),
      ];
      expect(savingsPercent(list, now), 60);
      // The rate is the one Save more shows: nearest percent.
      expect(savingsPercent(_month(income: 300000, spend: 100001), now), 67);
    });
  });

  test('tracked stats count spend and income, not transfers or members', () {
    expect(trackedStats(const []), (payments: 0, months: 0));
    final list = [
      entry(id: 1, at: DateTime.utc(2026, 8, 5)),
      entry(id: 2, at: DateTime.utc(2026, 12, 5), direction: Direction.credit),
      entry(id: 3, at: DateTime.utc(2026, 10, 5)),
      // Not payments: a transfer, a card bill, a guess in review, a member.
      entry(id: 4, ledgerClass: LedgerClass.transfer),
      entry(id: 5, ledgerClass: LedgerClass.transfer),
      entry(id: 6, ledgerClass: LedgerClass.needsReview),
      entry(
        id: 7,
        groupStatus: GroupStatus.clubbed,
        groupRole: GroupRole.member,
      ),
      // The anchor stands for its group, so it counts once.
      entry(
        id: 8,
        at: DateTime.utc(2026, 12, 6),
        groupStatus: GroupStatus.clubbed,
        groupRole: GroupRole.anchor,
      ),
    ];
    expect(trackedStats(list), (payments: 4, months: 5));
    expect(trackedStats([entry(ledgerClass: LedgerClass.transfer)]), (
      payments: 0,
      months: 0,
    ));
  });

  test('bank accounts group by bank and last four, busiest first', () {
    final list = [
      entry(id: 1, bank: 'HDFC', last4: '1111'),
      entry(id: 2, bank: 'ICICI', last4: '2222'),
      entry(id: 3, bank: 'ICICI', last4: '2222'),
      entry(id: 4, bank: 'SBI', last4: null),
    ];
    final banks = bankAccounts(list);
    expect(banks.first, (bank: 'ICICI', last4: '2222', payments: 2));
    expect(banks.length, 3);
    expect(banks.any((b) => b.bank == 'SBI' && b.last4 == null), isTrue);
  });

  test('bank accounts merge XXX773 and XX2773 into one account', () {
    final list = [
      entry(id: 1, bank: 'Canara', last4: '773'),
      entry(id: 2, bank: 'Canara', last4: '2773'),
      entry(id: 3, bank: 'Canara', last4: '773'),
      entry(id: 4, bank: 'Canara', last4: '9999'),
      entry(id: 5, bank: 'Canara', last4: null),
      entry(id: 6, bank: 'Canara', last4: null),
      entry(id: 7, bank: 'Other', last4: '2773'),
    ];
    final banks = bankAccounts(list);
    expect(banks.first, (bank: 'Canara', last4: '2773', payments: 3));
    expect(banks.length, 4);
    expect(banks.any((b) => b.last4 == '9999' && b.payments == 1), isTrue);
    expect(banks.any((b) => b.last4 == null && b.payments == 2), isTrue);
    expect(banks.any((b) => b.bank == 'Other'), isTrue);
  });

  test('bank accounts leave out hand-added rows and count only payments', () {
    final list = [
      entry(id: 1),
      entry(id: 2, bank: 'Manual', last4: null),
      entry(id: 3, ledgerClass: LedgerClass.transfer),
      entry(id: 4, bank: 'SBI', ledgerClass: LedgerClass.needsReview),
    ];
    expect(bankAccounts(list), [
      (bank: 'HDFC', last4: '4521', payments: 1),
      (bank: 'SBI', last4: '4521', payments: 0),
    ]);
  });

  test('a cash part is not another payment', () {
    final list = [entry(id: 1), entry(id: 2, cashPartOf: 1)];
    expect(trackedStats(list).payments, 1);
  });

  test('month spend leaves out transfers', () {
    final list = [
      entry(id: 1, paise: 1000, at: DateTime.utc(2026, 12, 2, 6)),
      entry(
        id: 2,
        paise: 9000,
        at: DateTime.utc(2026, 12, 2, 6),
        ledgerClass: LedgerClass.transfer,
      ),
    ];
    expect(monthSpend(list, now), 1000);
  });

  group('year data', () {
    test('under, over, untracked and future days', () {
      // Budget 31000 paise in a 31-day month: 1000 a day.
      final list = [
        entry(id: 1, paise: 500, at: DateTime.utc(2026, 12, 2, 6)),
        entry(id: 2, paise: 5000, at: DateTime.utc(2026, 12, 3, 6)),
        entry(
          id: 3,
          paise: 5000,
          direction: Direction.credit,
          at: DateTime.utc(2026, 12, 4, 6),
        ),
      ];
      final data = yearData(list, 31000, now);
      final dec = data.months.last;
      expect((dec.year, dec.month), (2026, 12));
      expect(dec.days[0], DayState.untracked);
      expect(dec.days[1], DayState.under);
      expect(dec.days[2], DayState.over);
      expect(dec.days[3], DayState.under);
      expect(dec.days[10], DayState.future);
      // It starts at the first month with a payment.
      expect(data.months.length, 1);
      expect(data.trackedDays, 9);
      expect(data.underDays, 8);
      expect(data.bestMonth, 12);
      expect(data.bestMonthUnder, 8);
      expect(data.longestStreak, 7);
    });

    test('no payments at all: nothing tracked', () {
      final data = yearData(const [], 1000, now);
      expect(data.months.length, 1);
      expect(data.trackedDays, 0);
      expect(data.underDays, 0);
      expect(data.bestMonthUnder, 0);
    });

    test('rolls over the year boundary', () {
      final data = yearData(
        [entry(at: DateTime.utc(2024, 1, 2))],
        1000,
        DateTime.utc(2026, 2, 3),
      );
      // No more than the most the page shows.
      expect(data.months.length, yearMonths);
      expect(data.months.first.year, 2025);
      expect(data.months.first.month, 8);
    });
  });

  test('milestones count payments as Payments tracked does', () {
    final list = [
      entry(id: 1),
      entry(id: 2, ledgerClass: LedgerClass.transfer),
      entry(id: 3, direction: Direction.credit),
    ];
    final m = milestones(entries: list, ruleCount: 0, joined: null, now: now);
    expect(
      m.firstWhere((s) => s.milestone == Milestone.payments100).value,
      trackedStats(list).payments,
    );
  });

  test('milestones from ledger, rules and referral', () {
    final list = [
      for (var i = 0; i < 100; i++) entry(id: i, at: DateTime.utc(2026, 10, 1)),
    ];
    final m = milestones(entries: list, ruleCount: 0, joined: 2, now: now);
    MilestoneState of(Milestone x) => m.firstWhere((s) => s.milestone == x);
    expect(of(Milestone.tracked30).done, isTrue);
    expect(of(Milestone.tracked90).done, isFalse);
    expect(of(Milestone.tracked90).started, isTrue);
    expect(of(Milestone.payments100).done, isTrue);
    expect(of(Milestone.payments500).value, 100);
    expect(of(Milestone.firstRule).started, isFalse);
    expect(of(Milestone.invite).done, isTrue);
    final empty = milestones(
      entries: const [],
      ruleCount: 1,
      joined: 0,
      now: now,
    );
    expect(empty.first.value, 0);
  });
}
