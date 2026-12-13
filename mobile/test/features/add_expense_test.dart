import 'package:fincy/app/routes.dart';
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
      expect(find.text('Today'), findsOneWidget);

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

    shellTest('received switch shows income categories and saves a credit', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-cat-food')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-dir-1')));
      await tester.pumpAndSettle();
      expect(find.text('Add money received'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-cat-food')), findsNothing);
      expect(find.byKey(const ValueKey('add-cat-new')), findsNothing);
      final chips = find.byWidgetPredicate(
        (w) => w.key.toString().startsWith("[<'add-cat-"),
      );
      expect(
        tester.widget(chips.first).key,
        const ValueKey('add-cat-from_people'),
      );
      await tester.tap(_key('4'));
      await tester.tap(_key('8'));
      await tester.tap(_key('0'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(find.text('Added ₹480 received'), findsOneWidget);
      final entry = (await _ledger(tester, engine)).single;
      expect(entry.amount, const Paise(48000));
      expect(entry.direction, Direction.credit);
      expect(entry.category, 'from_people');
    });

    shellTest('date row picks an earlier day', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await tester.tap(find.byKey(const ValueKey('add-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('split-cal-yesterday')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('split-cal-done')));
      await tester.pumpAndSettle();
      expect(find.text('8 Dec 2026'), findsOneWidget);
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      final entry = (await _ledger(tester, engine)).single;
      // 12:00 IST on 8 Dec.
      expect(entry.occurredAt, DateTime.utc(2026, 12, 8, 6, 30));
    });

    shellTest(
      'prefilled route opens on received with amount, date and account',
      (tester) async {
        final engine = await openEngine(tester);
        final at = DateTime.utc(2026, 12, 5, 8, 15);
        await pumpApp(
          tester,
          engine,
          initialLocation: Routes.addPrefilled(
            direction: Direction.credit,
            amount: const Paise(48000),
            at: at,
            bank: 'HDFC',
            accountLast4: '1234',
          ),
        );
        expect(find.text('Add money received'), findsOneWidget);
        expect(find.bySemanticsLabel('Amount in rupees'), findsOneWidget);
        expect(find.text('5 Dec 2026'), findsOneWidget);
        await tester.tap(_save);
        await _settle(tester);
        final entry = (await _ledger(tester, engine)).single;
        expect(entry.amount, const Paise(48000));
        expect(entry.direction, Direction.credit);
        expect(entry.occurredAt, at);
        expect(entry.bank, 'HDFC');
        expect(entry.accountLast4, '1234');
      },
    );

    shellTest('a prefilled amount with paise keeps them until edited', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final at = DateTime.utc(2026, 12, 5, 8, 15);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.addPrefilled(
          direction: Direction.debit,
          amount: const Paise(48050),
          at: at,
        ),
      );
      expect(find.text('Add expense'), findsOneWidget);
      await tester.tap(_save);
      await _settle(tester);
      expect((await _ledger(tester, engine)).single.amount, const Paise(48050));
    });

    shellTest('typing after a prefill with paise drops the paise', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: Routes.addPrefilled(
          direction: Direction.debit,
          amount: const Paise(48050),
          at: DateTime.utc(2026, 12, 5, 8, 15),
        ),
      );
      await tester.tap(_key('1'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(
        (await _ledger(tester, engine)).single.amount,
        const Paise(4801 * 100),
      );
    });

    shellTest('re-picking the same day or the same direction changes nothing', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await tester.tap(find.byKey(const ValueKey('add-dir-0')));
      await tester.pump();
      expect(find.text('Add expense'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-date')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('split-cal-done')));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      // Dismissing the picker keeps the day too.
      await tester.tap(find.byKey(const ValueKey('add-date')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(
        (await _ledger(tester, engine)).single.occurredAt,
        DateTime.utc(2026, 12, 9, 6),
      );
    });

    shellTest('picking an earlier day then today saves as now', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      for (final chip in ['split-cal-yesterday', 'split-cal-today']) {
        await tester.tap(find.byKey(const ValueKey('add-date')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(chip)));
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('split-cal-done')));
        await tester.pumpAndSettle();
      }
      expect(find.text('Today'), findsOneWidget);
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(
        (await _ledger(tester, engine)).single.occurredAt,
        DateTime.utc(2026, 12, 9, 6),
      );
    });

    shellTest('a bad prefill is ignored', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/add?dir=sideways&amount=x&at=y',
      );
      expect(find.text('Add expense'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      for (final scale in [1.0, 2.0]) {
        shellTest('received fits 320 x 568 at scale $scale, dark: $dark', (
          tester,
        ) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            initialLocation: Routes.addPrefilled(
              direction: Direction.credit,
              amount: const Paise(48050),
              at: DateTime.utc(2026, 12, 5, 8, 15),
            ),
            dark: dark,
            textScale: scale,
            size: const Size(320, 568),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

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
