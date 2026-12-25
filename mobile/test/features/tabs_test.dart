import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/features/insights/category_page.dart';
import 'package:fincy/features/insights/category_rows.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy/widgets/thread_meter.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/widgets/section_header.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:fincy/widgets/cover_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

Finder _tab(int i) => find.byKey(ValueKey('insight-tab-$i'));

void main() {
  group('insights', () {
    Finder total() => find.byKey(const ValueKey('insights-total'));
    Finder shows(Finder of, String amount) =>
        find.descendant(of: of, matching: find.text(amount));
    Future<void> see(WidgetTester tester, Finder f) => tester
        .scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);

    shellTest('Spent shows the real month total, Received what is left', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      expect(month.spend.value, 386900);
      final left = month.income.value - month.spend.value;
      await pumpApp(tester, engine, initialLocation: '/insights');

      expect(find.text('Spent in December'), findsOneWidget);
      expect(shows(total(), '₹3,869'), findsOneWidget);

      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      expect(total(), findsNothing);
      expect(
        find.text(left < 0 ? 'Spent over what came in' : 'Still with you'),
        findsOneWidget,
      );
      expect(
        find.text(formatRupees(Paise(left.abs()), paise: false)),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'you received in December.',
          skipOffstage: false,
        ),
        findsOneWidget,
      );
      // A sum is on brass, never in a category's colour (#246).
      expect(find.byType(CoverCard), findsNothing);
      await see(tester, find.byKey(const ValueKey('insights-spent-row')));
      expect(
        shows(find.byKey(const ValueKey('insights-spent-row')), '₹3,869'),
        findsOneWidget,
      );
    });

    shellTest('uncategorised spending is one Other row', (tester) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      await see(tester, find.byType(CategoryRows));
      expect(find.byKey(const ValueKey('slice-row-other')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(CategoryRows),
          matching: find.byType(ThreadMeter),
        ),
        findsOneWidget,
      );
    });

    shellTest('rules split the spending into ranked category rows', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      final ledger = (await tester.runAsync(() => engine.watchLedger().first))!;
      final debits = ledger.where((e) => e.direction == Direction.debit);
      await tester.runAsync(
        () => engine.upsertRule(
          debits.first.upiId ?? debits.first.counterparty!,
          'food',
        ),
      );
      await pumpApp(tester, engine, initialLocation: '/insights');
      final food = find.byKey(const ValueKey('slice-row-food'));
      await see(tester, food);
      final other = find.byKey(const ValueKey('slice-row-other'));
      await see(tester, other);
      await tester.ensureVisible(food);
      await tester.pumpAndSettle();
      await tester.tap(food);
      await tester.pumpAndSettle();
      expect(find.byType(CategoryPage), findsOneWidget);
      expect(find.text('Food'), findsWidgets);
    });

    shellTest('received groups by payer', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      expect(find.text('Came in'), findsOneWidget);
      expect(find.byType(CategoryRows), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is ListRow && '${w.key}'.contains('source-'),
        ),
        findsWidgets,
      );
    });

    const noSpend =
        'Where your money went shows here once this month has spending.';
    const noIncome =
        'Where your money came from shows here once this month has money '
        'received.';
    for (final (name, spend, income) in [
      ('both', true, true),
      ('only spending', true, false),
      ('only money received', false, true),
      ('nothing', false, false),
    ]) {
      shellTest('each tab names its own money: $name', (tester) async {
        final engine = await openEngine(tester);
        final at = DateTime.utc(2026, 12, 5, 6);
        await tester.runAsync(() async {
          if (spend) {
            await engine.addManualExpense(
              amount: const Paise(10000),
              occurredAt: at,
              label: 'Cafe',
            );
          }
          if (income) {
            await engine.addManualIncome(
              amount: const Paise(70000),
              occurredAt: at,
              label: 'Asha',
            );
          }
        });
        await pumpApp(
          tester,
          engine,
          initialLocation: '/insights',
          size: const Size(390, 3000),
        );
        for (final received in [false, true]) {
          await tester.tap(_tab(received ? 1 : 0));
          await tester.pumpAndSettle();
          final has = received ? income : spend;
          expect(
            find.text('Where it went'),
            received ? findsNothing : findsOneWidget,
          );
          expect(
            find.text('Came in'),
            received && has ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(noSpend),
            !received && !has ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(noIncome),
            received && !has ? findsOneWidget : findsNothing,
          );
        }
      });
    }

    shellTest('View all on Received opens the payments, not Trends', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.addManualIncome(
          amount: const Paise(70000),
          occurredAt: DateTime.utc(2026, 12, 5, 6),
          label: 'Asha',
        ),
      );
      await pumpApp(tester, engine, initialLocation: '/insights');
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      final action = find.descendant(
        of: find.ancestor(
          of: find.text('Came in'),
          matching: find.byType(SectionHeader),
        ),
        matching: find.text('View all'),
      );
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final page = tester.widget<TransactionsPage>(
        find.byType(TransactionsPage),
      );
      expect(page.initial.direction, Direction.credit);
      expect(page.initial.from, DateTime.utc(2026, 12));
      expect(page.initial.to, DateTime.utc(2026, 12, 31));
    });

    shellTest('a ledger that fails to load offers a retry', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        overrides: [
          ledgerProvider.overrideWith((ref) {
            calls++;
            return calls == 1
                ? Stream<List<LedgerEntry>>.error(StateError('boom'))
                : engine.watchLedger();
          }),
        ],
      );
      expect(find.text('Insights did not load'), findsOneWidget);
      final retry = find.descendant(
        of: find.byType(ErrorState),
        matching: find.text('Try again'),
      );
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(total(), findsOneWidget);
    });

    shellTest('a failed ledger shows one error, not one per section', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        overrides: [
          ledgerProvider.overrideWith(
            (ref) => Stream<List<LedgerEntry>>.error(StateError('boom')),
          ),
          monthSummaryProvider.overrideWith(
            (ref, m) => Future<MonthSummary>.error(StateError('boom')),
          ),
        ],
      );
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Where it went'), findsNothing);
    });

    shellTest('tabs announce which one is selected', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      final node = tester.getSemantics(find.bySemanticsLabel('Spent').first);
      expect(node.flagsCollection.isSelected.name, 'isTrue');
      handle.dispose();
    });

    shellTest('an empty month shows zero totals, not a placeholder', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(shows(total(), '₹0'), findsOneWidget);
    });

    shellTest('a picked day says its total and opens its payments', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(10000),
          occurredAt: DateTime.utc(2026, 12, 9, 6),
          label: 'Cafe',
        ),
      );
      await pumpApp(tester, engine, initialLocation: '/insights');
      final wave = find.byType(MonthWave);
      // Past today's end: today is picked.
      await tester.tapAt(tester.getRect(wave).centerRight - const Offset(2, 0));
      await tester.pumpAndSettle();
      final row = find.byKey(const ValueKey('insights-wave-day'));
      expect(
        find.descendant(of: row, matching: find.text('9 December, ₹100')),
        findsOneWidget,
      );
      await tester.ensureVisible(row);
      await tester.tap(row);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      final page = tester.widget<TransactionsPage>(
        find.byType(TransactionsPage),
      );
      expect(page.initial.from, DateTime.utc(2026, 12, 9));
      expect(page.initial.to, DateTime.utc(2026, 12, 9));
    });

    shellTest('loading and error states for the totals', (tester) async {
      final engine = await openEngine(tester);
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        overrides: [
          monthSummaryProvider.overrideWith((ref, m) async {
            if (++calls == 1) throw StateError('read failed');
            return const MonthSummary(
              spend: Paise(12300),
              income: Paise(0),
              needsReview: 0,
            );
          }),
        ],
      );
      expect(find.text('Could not add up this month'), findsOneWidget);
      expect(total(), findsNothing);
      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(shows(total(), '₹123'), findsOneWidget);
    });

    shellTest('loading shows a message', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        reducedMotion: true,
        overrides: [
          monthSummaryProvider.overrideWith(
            (ref, _) => Completer<MonthSummary>().future,
          ),
        ],
      );
      expect(find.text('Adding up this month'), findsOneWidget);
    });
  });

  group('budgets and splits', () {
    for (final (path, title, empty) in [
      ('/splits', 'Splits', 'No open splits'),
    ]) {
      shellTest('$title shows its empty state and no numbers', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(
          tester,
          engine,
          initialLocation: path,
          // A signed-in phone: sign-in saved whose data this is.
          keys: MemoryKeyStore()..values['data_owner'] = 'u1'.codeUnits,
        );
        expect(find.text(title), findsWidgets);
        expect(find.text(empty), findsOneWidget);
        // The plain start: its ways in, not the shared empty box.
        expect(
          find.byKey(const ValueKey('splits-empty-split')),
          findsOneWidget,
        );
        if (path == '/budgets') {
          expect(find.textContaining('₹'), findsNothing);
          expect(find.textContaining(RegExp(r'\d')), findsNothing);
        }
      });
    }
  });

  group('edge cases', () {
    for (final path in ['/insights', '/budgets', '/splits']) {
      for (final dark in [true, false]) {
        for (final scale in [1.0, 2.0]) {
          shellTest(
            '$path at 320 x 568, scale $scale, ${dark ? 'dark' : 'light'}',
            (tester) async {
              final engine = await openEngine(tester, messages: sampleMessages);
              await pumpApp(
                tester,
                engine,
                initialLocation: path,
                dark: dark,
                textScale: scale,
                size: smallPhone,
                overrides: [
                  monthSummaryProvider.overrideWith(
                    (ref, _) async => const MonthSummary(
                      spend: Paise(99999999999),
                      income: Paise(99999999999),
                      needsReview: 0,
                    ),
                  ),
                ],
              );
              if (path == '/insights') {
                await tester.tap(_tab(0));
                await tester.pumpAndSettle();
              }
              await tester.drag(
                find.byType(SingleChildScrollView).first,
                const Offset(0, -2000),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            },
          );
        }
      }
    }
  });
}
