import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/shell/fincy_nav_bar.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/shell_harness.dart';

Finder _key(String k) => find.byKey(ValueKey('key-$k'));

/// The engine's database answers on real time, which the test clock does not
/// advance.
Future<void> _settle(WidgetTester t) async {
  await t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 200)),
  );
  await t.pumpAndSettle();
}

final _save = find.byKey(const ValueKey('add-save'));

Future<List<LedgerEntry>> _ledger(WidgetTester t, FincyEngine e) async =>
    (await t.runAsync(() => e.watchLedger().first))!;

void main() {
  group('Add expense', () {
    shellTest('a snack leaves the Save button uncovered', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      final before = tester.getRect(_save);
      showFincySnack(
        ScaffoldMessenger.of(tester.element(find.byType(AddExpensePage))),
        'Saved somewhere else',
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1)); // the bar's rise
      final snack = tester.getRect(find.byType(FincyCard).last);
      final save = tester.getRect(_save);
      expect(save.overlaps(snack), isFalse);
      expect(save.bottom, lessThan(before.bottom));
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(tester.getRect(_save), before);
    });

    shellTest('types, picks a category, saves through the engine', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/home');
      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();
      expect(find.byType(AddExpensePage), findsOneWidget);
      // Saved under today's IST date.
      expect(find.text('Dated today, 9 Dec 2026'), findsOneWidget);

      // Zero and the leading-zero keys do nothing until a real digit.
      await tester.tap(_key('0'));
      await tester.tap(_key('00'));
      await tester.pump();
      expect(find.text('Save'), findsOneWidget);
      await tester.tap(_save);
      await _settle(tester);
      expect(find.byType(AddExpensePage), findsOneWidget);

      await tester.tap(_key('4'));
      await tester.tap(_key('8'));
      await tester.tap(_key('6'));
      await tester.tap(_key('back'));
      await tester.tap(_key('6'));
      await tester.tap(find.byKey(const ValueKey('add-cat-groceries')));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);

      expect(tester.takeException(), isNull);
      expect(find.byType(AddExpensePage), findsNothing);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.text('Added ₹486'), findsOneWidget);
      // The confirmation floats above the nav bar instead of covering it.
      expect(
        tester
            .getBottomLeft(
              find
                  .descendant(
                    of: find.byType(SnackBar),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(FincyNavBar)).dy),
      );
      // Home's list shows the new row.
      expect(find.text('Groceries'), findsWidgets);
      final entry = (await _ledger(tester, engine)).single;
      expect(entry.amount, const Paise(48600));
      expect(entry.category, 'groceries');
      expect(entry.ledgerClass, LedgerClass.spend);
      expect(entry.occurredAt, DateTime.utc(2026, 12, 9, 6));
    });

    shellTest('backspace on nothing and a ten-digit amount are ignored', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await tester.tap(_key('back'));
      for (var i = 0; i < 10; i++) {
        await tester.tap(_key('9'));
      }
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(
        (await _ledger(tester, engine)).single.amount,
        const Paise(99999999900),
      );
    });

    shellTest('a failed save says so and stays', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      // With no table to write to, the write fails.
      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE transactions'),
      );
      await tester.tap(_key('5'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(find.byType(AddExpensePage), findsOneWidget);
      expect(
        find.text('Could not save this expense. Try again.'),
        findsOneWidget,
      );
    });

    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        shellTest('fits 320 x 568 at scale $scale, dark: $dark', (
          tester,
        ) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            initialLocation: '/add',
            dark: dark,
            textScale: scale,
            size: const Size(320, 568),
          );
          expect(tester.takeException(), isNull);
          expect(find.byType(AddExpensePage), findsOneWidget);
        });
      }
    }
  });
}
