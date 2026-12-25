import 'package:fincy/features/transactions/transactions_page.dart';
import 'dart:async';

import 'package:fincy/app/routes.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/shell/fincy_nav_bar.dart';
import 'package:fincy/features/shell/fincy_snack.dart';
import 'package:fincy/widgets/amount_calc.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/screen_header.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/shell_harness.dart';

Finder _key(String k) =>
    find.byKey(ValueKey('amount-key-${k == 'back' ? CalcKeys.backspace : k}'));

/// The screen's title; the button carries the same words.
Finder _title(String words) => find.descendant(
  of: find.byType(FincyScreenHeader),
  matching: find.text(words),
);

/// The date chips can sit under the fold, over the pinned pad.
Future<void> _openDates(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('add-date')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('add-date')));
}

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

/// Fills the name and note sheet and closes it.
Future<void> fillDetails(
  WidgetTester tester, {
  required String name,
  required String note,
}) async {
  await tester.tap(find.byKey(const ValueKey('add-details')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('add-name')), name);
  await tester.enterText(find.byKey(const ValueKey('add-note')), note);
  await tester.tap(find.byKey(const ValueKey('add-details-done')));
  await tester.pumpAndSettle();
}

void main() {
  group('Add expense', () {
    shellTest('a payment added now is stamped now', (tester) async {
      var clock = DateTime.utc(2026, 12, 9, 6);
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        clock: () => clock,
        initialLocation: '/add',
      );
      clock = clock.add(const Duration(minutes: 40));
      await tester.tap(_key('5'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      final all = await _ledger(tester, engine);
      expect(all.single.occurredAt.toUtc(), clock);
    });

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
      final snack = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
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
      await tester.tap(find.byKey(const ValueKey('nav-plus')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a payment').last);
      await tester.pumpAndSettle();
      expect(find.byType(AddExpensePage), findsOneWidget);
      // Saved under today's IST date.
      expect(find.text('Today'), findsOneWidget);

      // A zero is no amount: the button does nothing until a real digit.
      await tester.tap(_key('0'));
      await tester.tap(_key('0'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect(find.byType(AddExpensePage), findsOneWidget);

      await tester.tap(_key('4'));
      await tester.tap(_key('8'));
      await tester.tap(_key('6'));
      await tester.tap(_key('back'));
      await tester.tap(_key('6'));
      final groceries = find.byKey(const ValueKey('add-cat-groceries'));
      await tester.ensureVisible(groceries);
      await tester.pumpAndSettle();
      await tester.tap(groceries);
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

    shellTest('back during a save closes only the Add screen', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/home');
      final router = GoRouter.of(tester.element(find.byType(HomePage)));
      unawaited(router.push(Routes.transactions));
      await _settle(tester);
      unawaited(router.push(Routes.add));
      await _settle(tester);
      await tester.tap(_key('5'));
      await tester.pump();
      await tester.tap(_save);
      router.pop();
      // The write and the list's re-read run on real time: a pumpAndSettle
      // would spin on a loading state while they do.
      for (var i = 0; i < 30; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(TransactionsPage), findsOneWidget);
      expect(find.text('Added ₹5'), findsOneWidget);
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
      expect(find.text('Could not save this. Try again.'), findsOneWidget);
    });

    shellTest('received switch shows income categories and saves a credit', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      expect(_title('Add expense'), findsOneWidget);
      expect(find.byKey(const ValueKey('add-cat-food')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-dir-1')));
      await tester.pumpAndSettle();
      expect(_title('Add money received'), findsOneWidget);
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

    shellTest('a name and a note title the entry and are shown', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/home');
      await tester.tap(find.byKey(const ValueKey('nav-plus')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a payment').last);
      await tester.pumpAndSettle();
      await fillDetails(tester, name: ' Chai wala ', note: 'two cups');
      expect(find.text('Chai wala'), findsOneWidget);
      // Reopened, the sheet holds what was typed.
      await tester.tap(find.byKey(const ValueKey('add-details')));
      await tester.pumpAndSettle();
      expect(find.text('two cups'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-details-done')));
      await tester.pumpAndSettle();
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);

      final entry = (await _ledger(tester, engine)).single;
      expect(entry.counterparty, 'Chai wala');
      expect(entry.note, 'two cups');
      // Home's row is titled by the name; the detail page shows the note.
      expect(find.text('Chai wala'), findsWidgets);
      final context = tester.element(find.byType(HomePage));
      unawaited(GoRouter.of(context).push(Routes.txn(entry.id)));
      await _settle(tester);
      expect(find.text('two cups'), findsOneWidget);
    });

    shellTest('a note alone keeps the category as the title', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await fillDetails(tester, name: '  ', note: 'two cups');
      expect(find.text('Note added'), findsOneWidget);
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      final entry = (await _ledger(tester, engine)).single;
      expect(entry.counterparty, 'Food');
      expect(entry.note, 'two cups');
    });

    shellTest('date row picks an earlier day', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await _openDates(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('date-day-7')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('date-done')));
      await tester.pumpAndSettle();
      expect(find.text('7 Dec 2026'), findsOneWidget);
      await tester.tap(_key('7'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      final entry = (await _ledger(tester, engine)).single;
      // 12:00 IST on 7 Dec.
      expect(entry.occurredAt, DateTime.utc(2026, 12, 7, 6, 30));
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
        expect(_title('Add money received'), findsOneWidget);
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
      expect(_title('Add expense'), findsOneWidget);
      // The keypad shows what will be saved, paise and all.
      expect(find.bySemanticsLabel('Amount in rupees'), findsOneWidget);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Amount in rupees')).value,
        contains('480.50'),
      );
      await tester.tap(_save);
      await _settle(tester);
      expect(find.text('Added ₹480.50'), findsOneWidget);
      expect((await _ledger(tester, engine)).single.amount, const Paise(48050));
    });

    shellTest('typing after a prefill replaces the amount', (tester) async {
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
      expect((await _ledger(tester, engine)).single.amount, const Paise(100));
    });

    shellTest('re-picking the same day or the same direction changes nothing', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await tester.tap(find.byKey(const ValueKey('add-dir-0')));
      await tester.pump();
      expect(_title('Add expense'), findsOneWidget);
      await _openDates(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('date-done')));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);
      // Dismissing the picker keeps the day too.
      await _openDates(tester);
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
      for (final chip in ['add-day-yesterday', 'add-day-today']) {
        await tester.ensureVisible(find.byKey(ValueKey(chip)));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(ValueKey(chip)));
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

    shellTest('a sum is added up and paise can be typed', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(tester, engine, initialLocation: '/add');
      await tester.tap(_key('4'));
      await tester.tap(_key('.'));
      await tester.tap(_key('5'));
      await tester.tap(find.byKey(const ValueKey('amount-pad-calc')));
      await tester.pumpAndSettle();
      await tester.tap(_key(CalcKeys.add));
      await tester.tap(_key('2'));
      await tester.pump();
      expect(find.text('4.5 + 2'), findsOneWidget);
      expect(find.text('₹6.50'), findsOneWidget);
      // A sum that comes to nothing cannot be saved.
      await tester.tap(_key(CalcKeys.subtract));
      await tester.tap(_key('9'));
      await tester.pump();
      expect(tester.widget<FincyButton>(_save).onPressed, isNull);
      await tester.tap(_key('back'));
      await tester.tap(_key('back'));
      await tester.pump();
      await tester.tap(_save);
      await _settle(tester);
      expect((await _ledger(tester, engine)).single.amount, const Paise(650));
    });

    for (final size in const [Size(390, 844), Size(320, 640)]) {
      shellTest('the pad keys are on screen at ${size.width}', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(tester, engine, initialLocation: '/add', size: size);
        await tester.pumpAndSettle();
        // On the narrow phone the pad has opened in a sheet by itself.
        expect(
          find.byKey(const ValueKey('add-pad-sheet')),
          size.width < 360 ? findsOneWidget : findsNothing,
        );
        for (final key in ['1', 'back']) {
          expect(_key(key).hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    shellTest('a bad prefill is ignored', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/add?dir=sideways&amount=x&at=y',
      );
      expect(_title('Add expense'), findsOneWidget);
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
          if (scale == 2) {
            // The keys are below the fold, so they opened with the page.
            final sheet = find.byKey(const ValueKey('add-pad-sheet'));
            final key = find.descendant(
              of: sheet,
              matching: find.byKey(const ValueKey('amount-key-7')),
            );
            await tester.tap(key);
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const ValueKey('add-pad-done')),
            );
            await tester.tap(find.byKey(const ValueKey('add-pad-done')));
            await tester.pumpAndSettle();
            expect(
              tester
                  .widget<Text>(find.byKey(const ValueKey('amount-total')))
                  .data,
              '₹7',
            );
            expect(tester.takeException(), isNull);
          }
          final padDone = find.byKey(const ValueKey('add-pad-done'));
          if (padDone.evaluate().isNotEmpty) {
            await tester.ensureVisible(padDone);
            await tester.tap(padDone);
            await tester.pumpAndSettle();
          }
          // The longest name and note still fit, on the form and in the sheet.
          await tester.ensureVisible(find.byKey(const ValueKey('add-details')));
          await fillDetails(tester, name: 'W' * 40, note: 'W ' * 100);
          expect(tester.takeException(), isNull);
          await tester.tap(find.byKey(const ValueKey('add-details')));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}
