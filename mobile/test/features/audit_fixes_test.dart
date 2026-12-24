import 'package:fincy/app/mask_amounts.dart';
import 'package:fincy/features/budgets/budget_detail_page.dart';
import 'package:fincy/features/calendar/calendar_providers.dart';
import 'package:fincy/features/calendar/day_sheet.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_overview.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy/features/today/today_providers.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/widgets/day_heading.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import '../support/entries.dart';
import '../support/pick_just.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';
import 'today/today_harness.dart';

final _dec9 = DateTime.utc(2026, 12, 9, 6);

class _Masked extends MaskAmountsNotifier {
  @override
  bool build() => true;
}

class _NoPending extends PendingNotifier {
  @override
  Future<PendingState> build() async => const PendingState();
}

/// Today's money: one payment, one received, one moved between own accounts.
final _mixed = [
  entry(id: 1, paise: 48650, at: todayNow),
  entry(
    id: 2,
    paise: 100000,
    direction: Direction.credit,
    counterparty: 'Asha',
    at: todayNow,
  ),
  entry(
    id: 3,
    paise: 700000,
    ledgerClass: LedgerClass.transfer,
    counterparty: 'Own account',
    at: todayNow,
  ),
];

Future<void> _mountReceipt(WidgetTester tester, {bool masked = false}) =>
    mountToday(
      tester,
      const TodayPage(),
      scroll: false,
      overrides: [
        ledgerOf(_mixed),
        todayPaymentsProvider.overrideWith((ref) => Stream.value(const [])),
        monthSpendProvider.overrideWith(
          (ref, month) async => {10: const Paise(48650)},
        ),
        if (masked) maskAmountsProvider.overrideWith(_Masked.new),
      ],
    );

void main() {
  test(
    'a day heading says Today, Yesterday, else the weekday and date',
    () async {
      await initializeDateFormatting('en');
      final l10n = lookupAppLocalizations(const Locale('en'));
      String label(DateTime day) => dayLabel(l10n, 'en', day, now: _dec9);
      expect(label(DateTime.utc(2026, 12, 9)), 'Today');
      expect(label(DateTime.utc(2026, 12, 8)), 'Yesterday');
      expect(label(DateTime.utc(2026, 12, 1)), 'Tuesday, 1 December');
      expect(label(DateTime.utc(2025, 12, 1)), 'Monday, 1 December 2025');
    },
  );

  testWidgets('hidden amounts hide "of ₹Y" and the settle-up, spoken too', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpFincy(
      tester,
      Scaffold(
        body: AmountMask(
          masked: true,
          child: Column(
            children: [
              TransactionRow(
                entry: entry(paise: 120000, myShare: 120000, paidPaise: 500000),
                now: _dec9,
              ),
              TransactionRow(
                entry: entry(
                  id: 2,
                  paise: 30000,
                  paidPaise: 90000,
                  settledPaise: 60000,
                ),
                now: _dec9,
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.textContaining(RegExp(r'[0-9],[0-9]{3}')), findsNothing);
    expect(find.textContaining('₹600'), findsNothing);
    expect(find.textContaining('of ₹ ••••'), findsNWidgets(2));
    expect(find.bySemanticsLabel(RegExp(r'₹(600|900|5,000)')), findsNothing);
    handle.dispose();
  });

  shellTest('Owed to you opens the splits overview', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      overrides: [
        ledgerOf([entry()]),
        balanceSummaryProvider.overrideWith(
          (ref, month) async => const BalanceSummary(
            owedToYou: 5000,
            youOwe: 0,
            lentThisMonth: 0,
            borrowedThisMonth: 0,
          ),
        ),
        pendingPeopleProvider.overrideWith(_NoPending.new),
      ],
    );
    await tester.tap(find.byKey(const ValueKey('owed-chip')));
    await tester.pumpAndSettle();
    expect(find.byType(SplitsOverviewPage), findsOneWidget);
  });

  for (final received in [false, true]) {
    shellTest('the day sheet keeps to its side, received $received', (
      tester,
    ) async {
      await mountToday(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDaySheet(
              context,
              month: (year: 2026, month: 12),
              day: 10,
              today: 10,
              received: received,
            ),
            child: const Text('open'),
          ),
        ),
        overrides: [
          ledgerOf(_mixed),
          monthSpendProvider.overrideWith(
            (ref, month) async => {10: const Paise(48650)},
          ),
        ],
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // Header, total and rows: one side only, never the transfer.
      expect(
        find.text('Today · ${received ? 'Received' : 'Spent'}'),
        findsOneWidget,
      );
      final row = tester.widget<TransactionRow>(find.byType(TransactionRow));
      expect(row.entry.id, received ? 2 : 1);
      expect(find.text(received ? '₹1,000' : '₹486.50'), findsOneWidget);
    });
  }

  shellTest('the receipt adds up: money in and moved money stand apart', (
    tester,
  ) async {
    await _mountReceipt(tester);
    final heading = tester.getTopLeft(find.text('Not in the total')).dy;
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    // The one spend line, then the total it adds up to.
    expect(find.text('₹486.50'), findsNWidgets(2));
    expect(tester.getTopLeft(find.text('Swiggy')).dy, lessThan(y('Total')));
    expect(y('Total'), lessThan(heading));
    expect(y('+₹1,000'), greaterThan(heading));
    expect(y('↔ ₹7,000'), greaterThan(heading));
  });

  shellTest('Today hides amounts with Home, and a tap peeks', (tester) async {
    await _mountReceipt(tester, masked: true);
    expect(find.textContaining('486'), findsNothing);
    expect(find.textContaining('7,000'), findsNothing);
    await tester.tap(find.text('Total'));
    await tester.pump();
    expect(find.text('↔ ₹7,000'), findsOneWidget);
    await tester.pump(peekDuration);
    expect(find.textContaining('7,000'), findsNothing);
  });

  shellTest('what Fincy sorted stands apart and can be changed', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: [known()]);
    await mountToday(tester, const TodayPage(), engine: engine, scroll: false);
    final id = (await todayOf(tester, engine)).single.entry.id;
    expect(find.byKey(ValueKey('today-sorted-$id')), findsOneWidget);
    expect(find.textContaining('sorted by Fincy'), findsOneWidget);
    expect(find.byKey(const ValueKey('today-looks-right')), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('change-$id')));
    await settleReal(tester);
    await pickJust(tester, 'shopping');
    await settleReal(tester);
    final entries = (await tester.runAsync(() => engine.watchLedger().first))!;
    expect(entries.single.category, 'shopping');
    expect(find.byKey(ValueKey('today-sorted-$id')), findsNothing);
  });

  shellTest('early in a month the days before still have a total', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      now: DateTime.utc(2026, 12, 1, 6),
      size: const Size(390, 1600),
      overrides: [
        ledgerOf([entry(at: DateTime.utc(2026, 11, 29, 6))]),
        monthSpendProvider.overrideWith(
          (ref, month) async =>
              month.month == 11 ? {29: const Paise(48600)} : <int, Paise>{},
        ),
      ],
    );
    final heading = find.byType(DayHeading);
    expect(
      find.descendant(of: heading, matching: find.text('₹486')),
      findsOneWidget,
    );
  });

  shellTest('a linked row under money received says how many it holds', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    LedgerEntry credit(int id, {GroupRole? role}) => entry(
      id: id,
      direction: Direction.credit,
      groupId: role == null ? null : 7,
      groupRole: role,
      groupStatus: role == null ? null : GroupStatus.clubbed,
    );
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/txn/1',
      size: const Size(390, 2400),
      overrides: [
        ledgerOf([
          credit(1),
          credit(2, role: GroupRole.anchor),
          credit(3, role: GroupRole.member),
        ]),
      ],
    );
    expect(find.textContaining('Linked · 2 payments'), findsOneWidget);
  });

  shellTest('a category page budget opens that budget', (tester) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await tester.runAsync(
      () => engine.setBudget(category: 'food', monthlyPaise: 100000),
    );
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      initialLocation: '/insights/category?key=food',
      size: const Size(390, 2400),
    );
    await tester.tap(find.byKey(const ValueKey('slice-budget')));
    await tester.pumpAndSettle();
    final page = tester.widget<BudgetDetailPage>(find.byType(BudgetDetailPage));
    expect(page.category, 'food');
  });
}
