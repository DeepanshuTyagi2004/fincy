import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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
      await pumpApp(tester, engine, initialLocation: '/insights');
      await tester.tap(_tab(0));
      await tester.pumpAndSettle();
      expect(find.text('Spending overview'), findsOneWidget);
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

    shellTest('no category numbers: the pies card is an honest empty state', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/insights');
      expect(find.text('Categories arrive with the next update'), findsOne);
      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(find.textContaining('categories'), findsNothing);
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
          currentMonthSummaryProvider.overrideWith(
            (ref) => Completer<MonthSummary>().future,
          ),
        ],
      );
      expect(find.text('Adding up this month'), findsOneWidget);
    });
  });

  group('budgets and splits', () {
    for (final (path, title, empty) in [
      ('/budgets', 'Budgets', 'Budgets are coming'),
      ('/splits', 'Splits', 'Splits are coming'),
    ]) {
      shellTest('$title shows its empty state and no numbers', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(tester, engine, initialLocation: path);
        expect(find.text(title), findsWidgets);
        expect(find.text(empty), findsOneWidget);
        expect(find.byType(EmptyState), findsOneWidget);
        expect(find.byType(DotMatrix), findsNothing);
        expect(find.textContaining('₹'), findsNothing);
        expect(find.textContaining(RegExp(r'\d')), findsNothing);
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
                  currentMonthSummaryProvider.overrideWith(
                    (ref) async => const MonthSummary(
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
