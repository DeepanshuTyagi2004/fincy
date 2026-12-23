import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/fincy_motion.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/shell/fincy_nav_bar.dart';
import 'package:fincy/features/onboarding/sms_disclosure_page.dart';
import 'package:fincy/platform/contract.g.dart' show SmsPermissionStateMsg;
import 'package:fincy/features/home/home_header.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/calendar/calendar_page.dart';
import 'package:fincy/features/home/hero_card.dart';
import 'package:fincy/features/calendar/calendar_providers.dart';
import 'package:fincy/features/calendar/month_calendar_card.dart';
import 'package:fincy/widgets/fluted_hero.dart';
import 'package:fincy/features/home/recent_list.dart';
import 'package:fincy/features/transaction/transaction_row.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/widgets/pill.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/fake_host_api.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';
import 'today/today_harness.dart' show guessed, noGuess;

/// Tall enough that the rows clear the floating nav bar.
const _tall = Size(390, 2400);

final _swap = find.byKey(const ValueKey('hero-swap'));

/// An amount on the hero (the calendar card shows the month total too).
Finder _money(Paise p, {bool paise = true}) => find.descendant(
  of: find.byType(HeroCard),
  matching: find.text(formatRupees(p, paise: paise), findRichText: true),
);

MonthSummary _month({
  int spend = 0,
  int income = 0,
  int review = 0,
  int unsure = 0,
}) => MonthSummary(
  spend: Paise(spend),
  income: Paise(income),
  needsReview: review,
  unsure: unsure,
);

/// Month summaries by month number, for the pill comparisons.
Override _months(Map<int, MonthSummary> byMonth) =>
    monthSummaryProvider.overrideWith((ref, m) => byMonth[m.month] ?? _month());

/// The same-days comparison the Insights Compare tile reads (#121).
Override _sameDays({required int spend, required int last}) {
  PeriodSummary summary(int paise) => PeriodSummary(
    spend: Paise(paise),
    income: const Paise(0),
    count: 1,
    byCategory: const {},
    byDay: const [],
    settled: true,
  );
  final range = (
    fromUtc: DateTime.utc(2026, 11, 30, 18, 30),
    toUtc: DateTime.utc(2026, 12, 1, 18, 30),
  );
  return compareProvider.overrideWith(
    (ref, query) async => CompareResult(
      comparison: Comparison(
        a: summary(spend),
        b: summary(last),
        categoryDeltas: const {},
      ),
      a: range,
      b: [range],
    ),
  );
}

/// The hero's month-over-month pill (the week card has its own pill).
final _heroPill = find.descendant(
  of: find.byType(HeroCard),
  matching: find.byType(FincyPill),
);

void main() {
  group('clock', () {
    // 23:30 IST on 30 Nov 2026.
    final nov30 = DateTime.utc(2026, 11, 30, 18);
    var clock = nov30;
    Future<void> openOn(WidgetTester tester, FincyEngine engine) => pumpApp(
      tester,
      engine,
      smsGranted: null,
      importOnOpen: true,
      host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
      clock: () => clock,
    );

    shellTest('a resume on a later month refreshes the month label', (
      tester,
    ) async {
      clock = nov30;
      final engine = await openEngine(tester, messages: sampleMessages);
      await openOn(tester, engine);
      expect(find.text('Spent in November'), findsOneWidget);

      clock = DateTime.utc(2026, 12, 1, 4);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Spent in December'), findsOneWidget);
    });

    shellTest('the month label turns over at IST midnight', (tester) async {
      clock = nov30;
      final engine = await openEngine(tester, messages: sampleMessages);
      await openOn(tester, engine);
      expect(find.text('Spent in November'), findsOneWidget);

      // The timer was set for 00:00 IST, half an hour away.
      clock = DateTime.utc(2026, 11, 30, 18, 31);
      await tester.pump(const Duration(minutes: 31));
      await tester.pumpAndSettle();
      expect(find.text('Spent in December'), findsOneWidget);
    });
  });

  group('hero', () {
    shellTest('shows the month spent exactly, then received on swap', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      await pumpApp(tester, engine);
      expect(find.text('Spent in December'), findsOneWidget);
      expect(_money(month.spend), findsOneWidget);
      expect(_money(month.spend), findsOneWidget);
      expect(month.spend.value, 386900);

      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(find.text('Received in December'), findsOneWidget);
      expect(find.text('Spent in December'), findsNothing);
      expect(_money(month.income), findsOneWidget);

      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(find.text('Spent in December'), findsOneWidget);
      expect(_money(month.spend), findsOneWidget);
    });

    shellTest('the hero art scrolls with the page', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: smallPhone);
      final art = find.byType(FlutedHero);
      final rest = tester.getTopLeft(art).dy;
      expect(rest, 0);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(art).dy, lessThan(rest));
    });

    shellTest('a pull slides the whole page, art included; the scrim stays', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: smallPhone);
      final art = find.byType(FlutedHero);
      final scrim = find.byKey(const ValueKey('home-status-scrim'));
      final card = find.byType(HomeHeader);
      final artRest = tester.getTopLeft(art).dy;
      final cardRest = tester.getTopLeft(card).dy;
      final scrimRest = tester.getTopLeft(scrim).dy;
      final g = await tester.startGesture(const Offset(100, 300));
      for (var i = 0; i < 12; i++) {
        await g.moveBy(const Offset(0, 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final moved = tester.getTopLeft(card).dy - cardRest;
      expect(moved, greaterThan(40));
      expect(tester.getTopLeft(art).dy - artRest, closeTo(moved, .01));
      expect(tester.getTopLeft(scrim).dy, scrimRest);
      await g.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(art).dy, artRest);
    });

    shellTest('the hero art stays under the status bar at rest', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(tester.getTopLeft(find.byType(FlutedHero)).dy, 0);
    });

    for (final dark in [true, false]) {
      shellTest('a scrim fades the art at the top edge, dark: $dark', (
        tester,
      ) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(tester, engine, dark: dark, size: smallPhone);
        final scrim = find.byKey(const ValueKey('home-status-scrim'));
        Future<void> check() async {
          expect(
            tester.getTopLeft(scrim).dy,
            tester.getTopLeft(find.byType(HomePage)).dy,
          );
          final box = tester.widget<DecoratedBox>(
            find.descendant(of: scrim, matching: find.byType(DecoratedBox)),
          );
          final colors =
              ((box.decoration as BoxDecoration).gradient! as LinearGradient)
                  .colors;
          expect(colors.first.a, 1);
          expect(colors.last.a, 0);
        }

        await check();
        // It stays pinned while the page and its art scroll under it.
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pumpAndSettle();
        await check();
      });
    }

    shellTest('a failed month summary shows a dash, and retry recovers', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final real = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        overrides: [
          // The source of the totals fails once, then answers for real.
          monthSummaryProvider.overrideWith((ref, m) async {
            ref.watch(ledgerProvider);
            if (m.month == 12 && ++calls == 1) throw StateError('read failed');
            return engine.monthSummary(m.year, m.month);
          }),
        ],
      );
      expect(find.text('—'), findsOneWidget);
      expect(_money(const Paise(0)), findsNothing);
      expect(find.byKey(const ValueKey('hero-retry')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('hero-retry')));
      await tester.pumpAndSettle();
      expect(find.text('—'), findsNothing);
      expect(_money(real.spend), findsOneWidget);
    });

    shellTest('while the summary loads there is no amount and no retry', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        overrides: [
          monthSummaryProvider.overrideWith(
            (ref, _) => Completer<MonthSummary>().future,
          ),
        ],
      );
      expect(find.text('—'), findsOneWidget);
      expect(_money(const Paise(0)), findsNothing);
      expect(find.byKey(const ValueKey('hero-retry')), findsNothing);
      expect(_heroPill, findsNothing);
    });

    shellTest('the hero announces loading neutrally, failure only on error', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        overrides: [
          monthSummaryProvider.overrideWith(
            (ref, _) => Completer<MonthSummary>().future,
          ),
        ],
      );
      var node = tester.getSemantics(
        find.bySemanticsLabel('Spent in December'),
      );
      expect(node.value, "Loading this month's total.");
      expect(node.value, isNot(contains('Could not')));
      await tester.pumpWidget(const SizedBox());
      await pumpApp(
        tester,
        engine,
        overrides: [
          monthSummaryProvider.overrideWith(
            (ref, _) => Future<MonthSummary>.error(StateError('read failed')),
          ),
        ],
      );
      node = tester.getSemantics(find.bySemanticsLabel('Spent in December'));
      expect(node.value, "Could not read this month's total.");
      handle.dispose();
    });

    shellTest('the hero is a live region so the swap is announced', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      final node = tester.getSemantics(
        find.bySemanticsLabel('Spent in December'),
      );
      expect(node.flagsCollection.isLiveRegion, isTrue);
      handle.dispose();
    });

    shellTest('the swap button says what it will show', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(find.bySemanticsLabel('Show received'), findsOneWidget);
      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Show spent'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Spent in December'),
        findsNothing,
        reason: 'the label now reads Received in December',
      );
      handle.dispose();
    });

    shellTest('counts up on first show and lands on the total', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(find.byType(HomePage), findsOneWidget);
      // Settled: exact. (The count itself is covered in count_up_test.)
      expect(_money(const Paise(386900)), findsOneWidget);
    });

    shellTest('pill compares with last month: less, more, same', (
      tester,
    ) async {
      final cases = {
        'less': (
          spend: 30000,
          last: 40000,
          text: '25% less than the same days of Nov',
        ),
        'more': (
          spend: 50000,
          last: 40000,
          text: '25% more than the same days of Nov',
        ),
        'same': (
          spend: 40000,
          last: 40000,
          text: 'Level with the same days of Nov',
        ),
      };
      for (final c in cases.values) {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          overrides: [
            ledgerOf([entry()]),
            _months({12: _month(spend: c.spend)}),
            _sameDays(spend: c.spend, last: c.last),
          ],
        );
        expect(find.text(c.text), findsOneWidget, reason: c.text);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    });

    shellTest('the pill uses the Compare figure, not the whole last month', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([entry()]),
          // Whole November is 100000, so a whole-month pill would say 70%.
          _months({12: _month(spend: 30000), 11: _month(spend: 100000)}),
          _sameDays(spend: 30000, last: 40000),
        ],
      );
      expect(find.text('25% less than the same days of Nov'), findsOneWidget);
      expect(find.textContaining('70%'), findsNothing);
    });

    shellTest('no pill without spending last month', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(_heroPill, findsNothing);
    });

    shellTest('January compares with the December before', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        now: DateTime.utc(2027, 1, 5, 6),
        overrides: [
          ledgerOf([entry()]),
          _months({1: _month(spend: 20000)}),
          _sameDays(spend: 20000, last: 40000),
        ],
      );
      expect(find.text('Spent in January'), findsOneWidget);
      expect(find.text('50% less than the same days of Dec'), findsOneWidget);
    });

    shellTest('received view shows how many transactions need review', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([entry()]),
          _months({12: _month(income: 5000, review: 2)}),
        ],
      );
      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(find.text('2 transactions to review'), findsOneWidget);
    });

    shellTest('received view has no pill when nothing needs review', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(_heroPill, findsNothing);
    });

    shellTest('greets by the IST hour', (tester) async {
      final greetings = {
        DateTime.utc(2026, 12, 9, 6): 'Good morning',
        DateTime.utc(2026, 12, 9, 9): 'Good afternoon',
        DateTime.utc(2026, 12, 9, 14): 'Good evening',
      };
      for (final MapEntry(key: now, value: text) in greetings.entries) {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          now: now,
          overrides: [
            ledgerOf([entry()]),
          ],
        );
        expect(find.text(text), findsOneWidget, reason: text);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    });
  });

  group('actions', () {
    shellTest('Add opens the Add expense screen', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.byType(AddExpensePage), findsOneWidget);
    });

    shellTest('the calendar card shows the month and its spend', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(
        find.descendant(
          of: find.byType(MonthCalendarCard),
          matching: find.text('December'),
        ),
        findsOneWidget,
      );
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      expect(
        find.descendant(
          of: find.byType(MonthCalendarCard),
          matching: find.text(
            formatRupees(month.spend, paise: true),
            findRichText: true,
          ),
        ),
        findsOneWidget,
      );
    });

    shellTest('the hero and the calendar card format the month alike', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      final text = formatRupees(month.spend, paise: true);
      for (final where in [HeroCard, MonthCalendarCard]) {
        expect(
          find.descendant(
            of: find.byType(where),
            matching: find.text(text, findRichText: true),
          ),
          findsOneWidget,
          reason: '$where',
        );
      }
    });

    shellTest('an added expense shows in Recent as added by you', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(48600),
          occurredAt: DateTime.utc(2026, 12, 9, 5),
          label: 'Food',
          category: 'food',
        ),
      );
      await pumpApp(tester, engine, size: const Size(390, 2400));
      // Dated today, so Today's transactions shows it too: Recent is the one
      // that says who added it.
      expect(
        find.descendant(
          of: find.byType(RecentList),
          matching: find.textContaining('Added by you'),
        ),
        findsOneWidget,
      );
    });

    shellTest('Recent shows only the newest five', (tester) async {
      final engine = await openEngine(tester);
      await tester.runAsync(() async {
        for (var i = 1; i <= 7; i++) {
          await engine.addManualExpense(
            amount: Paise(i * 1000),
            occurredAt: DateTime.utc(2026, 12, 9, i),
            label: 'Item $i',
            category: 'food',
          );
        }
      });
      await pumpApp(tester, engine, size: const Size(390, 4000));
      final rows = tester.widget<RecentList>(find.byType(RecentList)).entries;
      expect(rows, hasLength(RecentList.count));
      expect(rows.map((e) => e.amount), [
        for (var i = 7; i > 2; i--) Paise(i * 1000),
      ]);
      expect(find.byType(TransactionRow), findsNWidgets(RecentList.count));
    });

    shellTest('Split opens the new split screen', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(find.text('Split'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
    });
  });

  group('just paid', () {
    shellTest('Home runs actions, calendar, Today, Just paid, then Recent', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [guessed(), noGuess(hour: 4), ...unbrandedMessages],
      );
      await pumpApp(
        tester,
        engine,
        size: _tall,
        now: DateTime.utc(2026, 12, 10, 6),
      );
      double top(Finder f) {
        expect(f, findsWidgets);
        return tester.getTopLeft(f.first).dy;
      }

      final order = [
        top(find.text('Add')),
        top(find.byType(MonthCalendarCard)),
        top(find.text("Today's transactions")),
        top(find.text('Just paid')),
        top(find.text('Recent')),
      ];
      expect(order, orderedEquals([...order]..sort()));
      expect(order.toSet(), hasLength(order.length));
    });

    shellTest('no section when nothing is asked', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: _tall);
      expect(find.text('Just paid'), findsNothing);
    });
  });

  group('this month', () {
    shellTest('shows the month with a labelled day grid', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      expect(
        find.descendant(
          of: find.byType(MonthCalendarCard),
          matching: find.text('December'),
        ),
        findsOneWidget,
      );
      for (final span in ['1–6', '7–13', '14–20', '21–27', '28–31']) {
        expect(find.text(span), findsOneWidget);
      }
    });

    shellTest('tapping the card opens the calendar on this month', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      await tester.tap(find.byType(MonthCalendarCard));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarPage), findsOneWidget);
      expect(find.text('December 2026'), findsOneWidget);
    });

    shellTest('the card carries the summary for screen readers', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine);
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      expect(
        find.bySemanticsLabel(
          RegExp(
            'December, ${RegExp.escape(formatRupees(month.spend, paise: true))} spent'
            r'\. Busiest day .*Opens the calendar',
          ),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('recent', () {
    shellTest('lists transactions newest first', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final ledger = (await tester.runAsync(() => engine.watchLedger().first))!;
      await pumpApp(tester, engine, size: _tall);
      final rows = tester
          .widgetList<TransactionRow>(find.byType(TransactionRow))
          .map((r) => r.entry.payeeLabel.name)
          .toList();
      expect(rows, [
        'rahul.k@okicici',
        'AMAZON PAY',
        'CHAI POINT',
        'SWIGGY',
        'BIGBASKET',
      ]);
      expect(ledger.map((e) => e.id), [4, 3, 2, 1, 5]);
      expect(find.text('+₹1,00,000', findRichText: true), findsOneWidget);
      expect(find.text('−₹1,499', findRichText: true), findsOneWidget);
      // Today's row shows a time, the others a date.
      expect(
        find.textContaining('9 Dec 2026', findRichText: true),
        findsNothing,
      );
      expect(
        find.textContaining('8 Dec 2026', findRichText: true),
        findsWidgets,
      );
    });

    shellTest('a row from today shows its time', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([entry(at: DateTime.utc(2026, 12, 9, 4, 30))]),
        ],
      );
      expect(
        find.textContaining('· 10:00 am', findRichText: true),
        findsOneWidget,
      );
    });

    shellTest('a long history still shows only the newest five', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([
            for (var i = 1; i <= 200; i++)
              entry(id: i, counterparty: 'Shop $i', paise: i * 100),
          ]),
        ],
      );
      await tester.scrollUntilVisible(
        find.text('Shop 5'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Shop 5'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(find.text('Shop 6'), findsNothing);
      expect(find.text('Shop 200'), findsNothing);
    });

    shellTest('a payee-less row is named from what Fincy knows', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        overrides: [
          ledgerOf([entry(counterparty: null)]),
        ],
      );
      expect(find.text('Unknown payee'), findsNothing);
      expect(find.text('UPI payment · HDFC'), findsOneWidget);
    });

    shellTest('a tap opens the detail and back returns to Home', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, size: _tall);
      await tester.tap(find.text('AMAZON PAY'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(find.byType(HomePage), findsOneWidget);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TransactionPage>(find.byType(TransactionPage)).id,
        3,
      );
      await tester.tap(find.byType(BackButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(TransactionPage), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsNothing);
      expect(find.byType(RecentList), findsOneWidget);
    });

    shellTest('reduced motion opens the detail at once', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, reducedMotion: true, size: _tall);
      await tester.tap(find.text('AMAZON PAY'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(TransactionPage), findsOneWidget);
    });
  });

  group('states', () {
    shellTest('loading', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        overrides: [ledgerProvider.overrideWith((ref) => const Stream.empty())],
      );
      expect(find.text('Loading your transactions'), findsOneWidget);
    });

    shellTest('the calendar card waits in a card of its own', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        overrides: [
          monthSpendProvider.overrideWith(
            (ref, m) => Completer<Map<int, Paise>>().future,
          ),
        ],
      );
      expect(find.text('Loading your transactions'), findsOneWidget);
      expect(find.byType(MonthCalendarCard), findsNothing);
    });

    shellTest('a failed month offers a retry that reads the ledger again', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      var failing = true;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        overrides: [
          monthSpendProvider.overrideWith((ref, m) {
            ref.watch(ledgerProvider);
            return failing
                ? Future<Map<int, Paise>>.error(StateError('boom'))
                : Future.value(const <int, Paise>{});
          }),
        ],
      );
      expect(find.text('Could not load your transactions'), findsOneWidget);
      expect(find.byType(MonthCalendarCard), findsNothing);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      failing = false;
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load your transactions'), findsNothing);
      expect(find.byType(MonthCalendarCard), findsOneWidget);
    });

    shellTest('empty on Android without SMS access offers to allow it', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        smsGranted: false,
        size: const Size(390, 2400),
      );
      expect(find.text('Allow SMS access'), findsNWidgets(2));
      await tester.tap(find.byKey(const ValueKey('empty-allow-sms')));
      await tester.pumpAndSettle();
      expect(find.byType(SmsDisclosurePage), findsOneWidget);
    });

    shellTest('empty on Android before the permission check shows loading', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, smsGranted: null, reducedMotion: true);
      expect(find.text('Loading your transactions'), findsOneWidget);
      expect(find.byType(HomeHeader), findsOneWidget);
      expect(find.text('Allow SMS access'), findsNothing);
    });

    shellTest('with data and SMS access off, a banner offers to allow it', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, smsGranted: false);
      expect(find.text('SMS access is off'), findsOneWidget);
      expect(find.text('AMAZON PAY'), findsNothing);
    });

    shellTest('with data and a failed catch-up, a banner retries it', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final host = FakeHostApi(inbox: sampleInbox())..failFromPage = 1;
      await pumpApp(
        tester,
        engine,
        smsGranted: null,
        importOnOpen: true,
        host: host,
      );
      expect(find.text("Couldn't check new messages"), findsOneWidget);
      expect(find.text('Spent in December'), findsOneWidget);
      expect(find.text('SMS access is off'), findsNothing);

      host.failFromPage = null;
      await tester.tap(find.widgetWithText(InkWell, 'Try again'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't check new messages"), findsNothing);
      expect(host.pageCalls, greaterThan(1));
    });

    shellTest('the failed banner goes away while a retry is running', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final gate = Completer<void>();
      final host = FakeHostApi(inbox: sampleInbox())..failFromPage = 1;
      await pumpApp(
        tester,
        engine,
        smsGranted: null,
        importOnOpen: true,
        host: host,
      );
      expect(find.text("Couldn't check new messages"), findsOneWidget);

      host
        ..failFromPage = null
        ..hold = gate.future;
      await tester.tap(find.widgetWithText(InkWell, 'Try again'));
      await tester.pump();
      await tester.pump();
      // It closes on the size spring while the retry still runs.
      await tester.pump(FincyDurations.l);
      await tester.pump(FincyDurations.m);
      expect(find.text("Couldn't check new messages"), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text("Couldn't check new messages"), findsNothing);
    });

    for (final dark in [true, false]) {
      shellTest('the failed banner fits at 320 x 568, scale 2.0, '
          '${dark ? 'dark' : 'light'}', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          size: smallPhone,
          textScale: 2,
          dark: dark,
          overrides: [importControllerProvider.overrideWith(_FailedImport.new)],
        );
        expect(find.text("Couldn't check new messages"), findsOneWidget);
        expect(tester.takeException(), isNull);
        final action = find.byKey(
          const ValueKey('import-failed-banner-action'),
        );
        expect(tester.getSemantics(action), isNotNull);
        expect(tester.getSize(action).height, greaterThanOrEqualTo(48));
      });
    }

    shellTest('empty on Android with SMS access waits for messages', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine);
      expect(find.text('No transactions yet'), findsOneWidget);
      expect(find.textContaining('New bank messages'), findsOneWidget);
      expect(find.text('Allow SMS access'), findsNothing);
    });

    shellTest('empty on iPhone says SMS tracking comes later', (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      try {
        final engine = await openEngine(tester);
        await pumpApp(tester, engine);
        expect(
          find.text(
            'Add a payment by hand, link Gmail or import a bank statement to start.',
          ),
          findsOneWidget,
        );
        expect(find.text('Allow SMS access'), findsNothing);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });

    // The empty ledger keeps Home's normal structure in every state.
    final emptyStates =
        <
          String,
          ({
            bool? granted,
            TargetPlatform? platform,
            List<Override> overrides,
            String text,
            String? action,
          })
        >{
          'permission missing': (
            granted: false,
            platform: null,
            overrides: const <Override>[],
            text:
                'Fincy reads your bank messages on this phone to find your transactions.',
            action: 'empty-allow-sms',
          ),
          'import running': (
            granted: true,
            platform: null,
            overrides: [
              importControllerProvider.overrideWith(_RunningImport.new),
            ],
            text: 'Checked 40 messages · Found 3 payments',
            action: null,
          ),
          'import rescanning': (
            granted: true,
            platform: null,
            overrides: [
              importControllerProvider.overrideWith(_RescanningImport.new),
            ],
            text: 'Checked 40 messages · Found 3 payments',
            action: null,
          ),
          'import done, still empty': (
            granted: true,
            platform: null,
            overrides: const <Override>[],
            text: 'New bank messages show up here once Fincy has read them.',
            action: 'empty-add',
          ),
        };
    for (final MapEntry(key: name, value: c) in emptyStates.entries) {
      for (final dark in [true, false]) {
        shellTest('empty ledger, $name, ${dark ? 'dark' : 'light'}: '
            'header and hero stay, message sits below', (tester) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            smsGranted: c.granted,
            reducedMotion: true,
            dark: dark,
            size: const Size(390, 2400),
            overrides: c.overrides,
          );
          expect(find.byType(HomeHeader), findsOneWidget);
          expect(find.byType(HeroCard), findsOneWidget);
          expect(find.byType(MonthCalendarCard), findsOneWidget);
          expect(find.text('Spent in December'), findsOneWidget);
          expect(_money(const Paise(0)), findsOneWidget);
          expect(find.text(c.text), findsOneWidget);
          // The message is under the hero, not drawn over the art.
          expect(
            tester.getTopLeft(find.text(c.text)).dy,
            greaterThan(tester.getBottomLeft(find.byType(HeroCard)).dy),
          );
          expect(tester.getTopLeft(find.byType(FlutedHero)).dy, 0);
          expect(find.text('See all'), findsNothing);
          for (final k in ['empty-allow-sms', 'empty-add']) {
            expect(
              find.byKey(ValueKey(k)),
              k == c.action ? findsOneWidget : findsNothing,
            );
          }
        });

        shellTest('empty ledger, $name, ${dark ? 'dark' : 'light'}: '
            'fits 320 x 568 at scale 2.0', (tester) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            smsGranted: c.granted,
            reducedMotion: true,
            dark: dark,
            size: smallPhone,
            textScale: 2,
            overrides: c.overrides,
          );
          expect(find.byType(HomeHeader), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }

    shellTest('empty ledger: the add action opens the add flow', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, size: const Size(390, 2400));
      await tester.tap(find.byKey(const ValueKey('empty-add')));
      await tester.pumpAndSettle();
      expect(find.byType(AddExpensePage), findsOneWidget);
    });

    shellTest('empty ledger, before the permission check, shows loading', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, smsGranted: null, reducedMotion: true);
      expect(find.byType(HeroCard), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    shellTest('error offers a retry that reloads', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        size: _tall,
        overrides: [
          ledgerProvider.overrideWith(
            (ref) => calls++ == 0
                ? Stream.error(StateError('boom'))
                : engine.watchLedger(),
          ),
        ],
      );
      expect(find.text('Could not load your transactions'), findsOneWidget);
      // The greeting stays on top, the art goes (no hero card to sit on it)
      // and the retry sits at the bottom, above the nav bar.
      expect(find.byType(HomeHeader), findsOneWidget);
      expect(find.byType(FlutedHero), findsNothing);
      final retry = tester.getBottomLeft(find.text('Try again')).dy;
      final nav = tester.getTopLeft(find.byType(FincyNavBar)).dy;
      expect(retry, lessThanOrEqualTo(nav));
      expect(retry, greaterThan(nav - Space.s16 - Sizes.button));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Could not load your transactions'), findsNothing);
      expect(find.text('AMAZON PAY'), findsOneWidget);
    });
  });

  group('edge cases', () {
    for (final dark in [true, false]) {
      shellTest('the error fits 320 x 568 at scale 2.0, dark: $dark', (
        tester,
      ) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          dark: dark,
          textScale: 2,
          size: smallPhone,
          overrides: [
            ledgerProvider.overrideWith(
              (ref) => Stream<List<LedgerEntry>>.error(StateError('boom')),
            ),
          ],
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Try again'), findsOneWidget);
      });
    }

    final huge = entry(
      paise: 99999999999,
      counterparty: 'P' * 60,
      direction: Direction.credit,
    );
    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        shellTest(
          'huge amount and 60-character payee at 320 x 568, scale $scale, '
          '${dark ? 'dark' : 'light'}',
          (tester) async {
            final engine = await openEngine(tester);
            await pumpApp(
              tester,
              engine,
              dark: dark,
              textScale: scale,
              size: smallPhone,
              overrides: [
                ledgerOf([huge, entry(id: 2, counterparty: 'Q' * 60)]),
                monthSummaryProvider.overrideWith(
                  (ref, _) => _month(spend: 99999999999, income: 99999999999),
                ),
              ],
            );
            // The header's three controls can push the swap below the fold.
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -320),
            );
            await tester.pumpAndSettle();
            await tester.tap(_swap);
            await tester.pumpAndSettle();
            await tester.drag(
              find.byType(CustomScrollView),
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    shellTest('light theme shows the same layout', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, dark: false);
      expect(find.text('Spent in December'), findsOneWidget);
      expect(find.text('December'), findsOneWidget);
      expect(find.text('Recent'), findsOneWidget);
    });
  });

  group('unsure and transfers', () {
    final list = [
      entry(id: 1, counterparty: 'Guessed', unsure: true),
      entry(id: 2, counterparty: 'Guessed too', unsure: true),
      entry(
        id: 3,
        counterparty: 'Own account',
        ledgerClass: LedgerClass.transfer,
        transfer: TransferKind.cardBill,
      ),
    ];

    shellTest('the hero shows "2 unsure" and opens the unsure list', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        reducedMotion: true,
        overrides: [
          ledgerOf(list),
          _months({12: _month(spend: 100000, unsure: 2)}),
        ],
      );
      expect(find.text('2 unsure'), findsOneWidget);
      // The transfer row is labelled and signless; the total stays as given.
      expect(
        find.descendant(
          of: find.byType(TransactionRow),
          matching: find.textContaining('Card bill'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('hero-note')));
      await tester.pumpAndSettle();
      expect(find.text('All transactions'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-1')), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-row-3')), findsNothing);
    });

    // A held guess this month, and another from last month, on the real engine.
    Future<FincyEngine> heldGuesses(WidgetTester tester) => openEngine(
      tester,
      messages: [
        for (final at in [
          DateTime.utc(2026, 12, 5, 6),
          DateTime.utc(2026, 11, 5),
        ])
          IncomingSms(
            sender: 'AD-ZZBANK',
            body: RawText('Rs 75.00 debited from A/c XX1111 to TEA STALL'),
            receivedAt: at,
          ),
      ],
    );

    shellTest(
      '"1 unsure" opens this month\'s one unsure row, not last month\'s',
      (tester) async {
        final engine = await heldGuesses(tester);
        await pumpApp(tester, engine, size: _tall, reducedMotion: true);
        expect(find.text('1 unsure'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('hero-note')));
        await tester.pumpAndSettle();
        expect(find.byType(TransactionRow), findsOneWidget);
        // The row says it is unsure.
        expect(find.textContaining('Unsure'), findsWidgets);
      },
    );

    shellTest('"1 transaction to review" opens this month\'s one row', (
      tester,
    ) async {
      final engine = await heldGuesses(tester);
      await pumpApp(tester, engine, size: _tall, reducedMotion: true);
      await tester.tap(_swap);
      await tester.pumpAndSettle();
      expect(find.text('1 transaction to review'), findsOneWidget);
      await tester.tap(_heroPill);
      await tester.pumpAndSettle();
      expect(find.byType(TransactionRow), findsOneWidget);
    });

    shellTest('no unsure payments shows no note', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        size: _tall,
        overrides: [
          ledgerOf(list),
          _months({12: _month(spend: 100000)}),
        ],
      );
      expect(find.byKey(const ValueKey('hero-note')), findsNothing);
    });
  });
}

/// Starts out mid-run; the layout tests need no run behind it.
class _RunningImport extends ImportController {
  @override
  ImportStatus build() => const ImportRunning(
    ImportProgress(
      scanned: 40,
      admitted: 3,
      parsed: 3,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    ),
  );
}

/// Starts out failed; the layout tests need no run behind it.
class _FailedImport extends ImportController {
  @override
  ImportStatus build() => const ImportFailed('read-failed');
}

class _RescanningImport extends ImportController {
  @override
  ImportStatus build() => const ImportRescanning(
    ImportProgress(
      scanned: 40,
      admitted: 3,
      parsed: 3,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    ),
  );
}
