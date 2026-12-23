import 'dart:async';

import 'package:flutter/rendering.dart';

import 'package:fincy/features/insights/category_breakdown.dart';
import 'package:fincy/features/insights/insights_providers.dart';
import 'package:fincy/features/transactions/transactions_page.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/pill.dart';
import 'package:fincy/widgets/section_header.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

Finder _digits(String text) => find.byWidgetPredicate(
  (w) => w is DotMatrix && w.semanticsLabel == text,
  description: 'dot digits $text',
);

Finder _tab(int i) => find.byKey(ValueKey('insight-tab-$i'));

double _pillLeft(WidgetTester tester) =>
    tester.getTopLeft(find.byKey(const ValueKey('insight-tab-pill'))).dx;

void main() {
  group('insights', () {
    shellTest('Spent shows the real month total, Received the income', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final month = (await tester.runAsync(
        () => engine.monthSummary(2026, 12),
      ))!;
      expect(month.spend.value, 386900);
      expect(month.income.value, greaterThan(0));
      final income = (month.income.value + 50) ~/ 100;
      await pumpApp(tester, engine, initialLocation: '/insights');

      expect(find.text('Spent in December'), findsOneWidget);
      expect(_digits('3,869'), findsOneWidget);
      expect(find.text('₹'), findsOneWidget);

      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      expect(find.text('Received in December'), findsOneWidget);
      expect(_digits('3,869'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (w) => w is DotMatrix && w.semanticsLabel == _grouped(income),
        ),
        findsOneWidget,
      );
    });

    shellTest('Overview shows spent and received side by side', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        // The habit cards below draw dots too; this test counts the overview's.
        overrides: [habitsProvider.overrideWith((ref) async => null)],
      );
      await tester.tap(_tab(0));
      await tester.pumpAndSettle();
      expect(find.text('Month overview'), findsOneWidget);
      expect(find.byType(DotMatrix), findsNWidgets(2));
      expect(_digits('3,869'), findsOneWidget);
      expect(find.text('₹'), findsNWidgets(2));
    });

    shellTest('the exact amount is the spoken value', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(find.semantics.byValue(RegExp(r'3,869\.00')), findsOneWidget);
      handle.dispose();
    });

    shellTest('uncategorised spending is one Other slice', (tester) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(find.byType(CategoryBreakdown), findsOneWidget);
      expect(find.text('1 category'), findsOneWidget);
      expect(find.text('100%'), findsWidgets);
      expect(find.text('Other'), findsWidgets);
    });

    shellTest('rules split the spending into ranked category slices', (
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
      expect(find.text('Food'), findsWidgets);
      expect(find.text('2 categories'), findsOneWidget);
      // Tapping the second pie shows it in the row under the chart.
      await tester.tap(find.byKey(const ValueKey('pie-1')));
      await tester.pump();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pie-detail')),
          matching: find.text('Other'),
        ),
        findsOneWidget,
      );
    });

    shellTest('received groups by payer', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      expect(find.text('Received in December'), findsOneWidget);
      expect(find.byType(CategoryBreakdown), findsOneWidget);
    });

    shellTest('no transactions: an honest empty state', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(find.text('Nothing to show yet'), findsOneWidget);
      // The others are "Top spends this month" and "Your patterns", which
      // have nothing yet either.
      expect(find.byType(EmptyState), findsNWidgets(3));
      expect(find.byType(CategoryBreakdown), findsNothing);
    });

    const headings = ['Month overview', 'Spending overview', 'Money received'];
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
        await pumpApp(tester, engine, initialLocation: '/insights');
        for (final tab in [0, 1, 2]) {
          await tester.tap(_tab(tab));
          await tester.pumpAndSettle();
          final received = tab == 2;
          final has = received ? income : spend;
          for (final (i, heading) in headings.indexed) {
            expect(
              find.text(heading),
              i == tab ? findsOneWidget : findsNothing,
            );
          }
          expect(
            find.text(noSpend),
            !received && !has ? findsOneWidget : findsNothing,
          );
          expect(
            find.text(noIncome),
            received && !has ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('1 category'),
            !received && has ? findsOneWidget : findsNothing,
          );
          expect(
            find.text('1 payer'),
            received && has ? findsOneWidget : findsNothing,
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
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      final action = find.descendant(
        of: find.ancestor(
          of: find.text('Money received'),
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
    });

    shellTest('the received total opens the money received, not the calendar', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final engine = await openEngine(tester);
      await tester.runAsync(
        () => engine.addManualIncome(
          amount: const Paise(70000),
          occurredAt: DateTime.utc(2026, 12, 5, 6),
          label: 'Asha',
        ),
      );
      for (final tab in [0, 2]) {
        await pumpApp(tester, engine, initialLocation: '/insights');
        await tester.tap(_tab(tab));
        await tester.pumpAndSettle();
        tester.semantics.tap(
          find.semantics.byPredicate(
            (n) =>
                n.value.contains('700.00') && n.hint == 'Opens these payments',
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        final page = tester.widget<TransactionsPage>(
          find.byType(TransactionsPage),
        );
        expect(page.initial.direction, Direction.credit);
        expect(page.initial.from, DateTime.utc(2026, 12));
        expect(page.initial.to, DateTime.utc(2026, 12, 31));
        await tester.pumpWidget(const SizedBox());
      }
      semantics.dispose();
    });

    shellTest('the card title stays on one line at 360 dp, count at the end', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        size: const Size(360, 780),
      );
      await tester.tap(_tab(1));
      await tester.pumpAndSettle();
      final title = find.descendant(
        of: find.byType(CategoryBreakdown),
        matching: find.text('Spent in December'),
      );
      final line = tester.renderObject<RenderParagraph>(title);
      expect(line.size.height, lessThan(line.text.style!.fontSize! * 2));
      // The count ends where the detail row ends.
      expect(
        tester.getTopRight(find.text('1 category')).dx,
        moreOrLessEquals(
          tester.getTopRight(find.byKey(const ValueKey('pie-detail'))).dx,
          epsilon: 1,
        ),
      );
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
      final error = find.descendant(
        of: find.byType(ErrorState),
        matching: find.text('Could not add up this month'),
      );
      expect(error, findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(ErrorState),
          matching: find.text('Try again'),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CategoryBreakdown), findsOneWidget);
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
      expect(find.text('Spending overview'), findsNothing);
    });

    shellTest('the month pill ends at the screen edge', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(
        tester.getTopRight(find.byType(FincyPill)).dx,
        moreOrLessEquals(390 - Space.screen, epsilon: 0.5),
      );
    });

    shellTest('each tab starts on its largest pie', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      await tester.tap(_tab(2));
      await tester.pumpAndSettle();
      final pie = tester.getSemantics(find.byKey(const ValueKey('pie-0')));
      expect(pie.flagsCollection.isSelected.name, 'isTrue');
    });

    shellTest('the selected pill slides to the tapped tab', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      final spent = _pillLeft(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final mid = _pillLeft(tester);
      expect(mid, greaterThan(spent));
      await tester.pumpAndSettle();
      expect(_pillLeft(tester), greaterThan(mid));
      await tester.tap(_tab(0));
      await tester.pumpAndSettle();
      expect(_pillLeft(tester), lessThan(spent));
    });

    shellTest('reduced motion moves the pill at once', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/insights',
        reducedMotion: true,
      );
      final spent = _pillLeft(tester);
      await tester.tap(_tab(2));
      await tester.pump();
      await tester.pump();
      expect(_pillLeft(tester), greaterThan(spent));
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
      expect(_digits('0'), findsOneWidget);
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
      expect(find.byType(DotMatrix), findsNothing);
      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(_digits('123'), findsOneWidget);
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
        expect(find.byType(EmptyState), findsOneWidget);
        expect(find.byType(DotMatrix), findsNothing);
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

String _grouped(int rupees) {
  final s = '$rupees';
  if (s.length <= 3) return s;
  final head = s.substring(0, s.length - 3);
  final pairs = <String>[];
  for (var i = head.length; i > 0; i -= 2) {
    pairs.insert(0, head.substring(i - 2 < 0 ? 0 : i - 2, i));
  }
  return '${pairs.join(',')},${s.substring(s.length - 3)}';
}
