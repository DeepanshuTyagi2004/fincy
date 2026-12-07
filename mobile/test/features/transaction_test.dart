import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/entries.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

Finder _rich(String text) => find.text(text, findRichText: true);

void main() {
  group('content', () {
    shellTest('a spend shows bank, last four, IST time and source', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      expect(find.text('Transaction'), findsOneWidget);
      expect(find.text('AMAZON PAY'), findsOneWidget);
      expect(_rich('−₹1,499.00'), findsOneWidget);
      expect(find.text('Spent'), findsOneWidget);
      expect(find.text('Paid from'), findsOneWidget);
      expect(find.text('ICICI ••9012'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      // 2026-12-08 00:00 UTC is 5:30 am in India.
      expect(find.text('8 Dec 2026, 5:30 am'), findsOneWidget);
      expect(find.text('Bank SMS, read on this phone'), findsOneWidget);
      expect(find.text('AMAZON PAY this month'), findsOneWidget);
      expect(find.text('₹1,499 · 1 payment'), findsOneWidget);
    });

    shellTest('income shows a plus, Received and the UPI id', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/4');
      expect(find.text('rahul.k@okicici'), findsOneWidget);
      expect(_rich('+₹1,00,000.00'), findsOneWidget);
      expect(find.text('Received'), findsOneWidget);
      expect(find.text('Received in'), findsOneWidget);
    });

    shellTest('an unknown direction needs review and has no payee', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([
            entry(
              direction: Direction.unknown,
              counterparty: null,
              last4: null,
              method: PaymentMethod.other,
            ),
          ]),
        ],
      );
      expect(find.text('Unknown payee'), findsOneWidget);
      expect(find.text('Needs review'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('HDFC'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.textContaining('this month'), findsNothing);
      expect(find.byType(DotMatrix), findsNothing);
    });

    shellTest('a card payment says Card', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([entry(method: PaymentMethod.card)]),
        ],
      );
      expect(find.text('Card'), findsOneWidget);
      expect(find.byIcon(Icons.credit_card_outlined), findsWidgets);
    });

    shellTest('the payee strip counts this payee in the entry month only', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([
            entry(id: 1, at: DateTime.utc(2026, 11, 10, 6), paise: 10000),
            // Five on one day: the strip stops at its row count.
            for (var i = 2; i <= 6; i++)
              entry(id: i, at: DateTime.utc(2026, 11, 10, 7), paise: 20000),
            // Not counted: another month, another payee, a credit.
            entry(id: 7, at: DateTime.utc(2026, 12, 2), paise: 99900),
            entry(id: 8, at: DateTime.utc(2026, 11, 3), counterparty: 'Zomato'),
            entry(
              id: 9,
              at: DateTime.utc(2026, 11, 4),
              direction: Direction.credit,
            ),
          ]),
        ],
      );
      expect(find.text('Swiggy in November'), findsOneWidget);
      expect(find.text('₹1,100 · 6 payments'), findsOneWidget);
    });

    shellTest('Change category stores a user rule for the payee', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.text('Change category'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      // The sheet shows the exact amount, paise too, like the detail.
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('−₹1,499.00', findRichText: true),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Groceries'));
      await tester.pumpAndSettle();
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules, hasLength(1));
      expect(rules.single.category, 'groceries');
      expect(rules.single.source, 'you');
      expect(find.text('Choose a category'), findsNothing);
      expect(find.textContaining('are now Groceries'), findsOneWidget);
      // The confirmation floats above the pinned buttons, not over them.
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
        lessThan(tester.getTopLeft(find.text('Split this')).dy),
      );
    });

    shellTest('a payment with no payee or UPI ID cannot be recategorised', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([entry(counterparty: null)]),
        ],
      );
      const why =
          'There is no payee to remember a category for on this '
          'payment.';
      expect(find.text(why), findsOneWidget);
      expect(
        tester
            .widget<FincyButton>(
              find.widgetWithText(FincyButton, 'Change category'),
            )
            .onPressed,
        isNull,
      );
      // The More sheet says the same and its row does nothing.
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      expect(find.text(why), findsNWidgets(2));
      await tester.tap(find.text('Change category').last);
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsNothing);
      expect(find.text('More'), findsOneWidget);
      expect((await tester.runAsync(engine.rules))!, isEmpty);
    });

    shellTest('the category sheet shows the payment and its category', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.text('Change category'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Payment on '), findsOneWidget);
      expect(find.textContaining(RegExp(r'^to ')), findsOneWidget);
      expect(find.textContaining('Every payment to'), findsOneWidget);
      // Only the current category (Other) is marked.
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      final other = find.byKey(const ValueKey('cat-other'));
      await tester.ensureVisible(other);
      expect(
        find.descendant(
          of: other,
          matching: find.byIcon(Icons.radio_button_checked),
        ),
        findsOneWidget,
      );
    });

    shellTest('a category that cannot be saved says so', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE category_rules'),
      );
      await tester.tap(find.text('Change category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Groceries'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save the category. Try again.'),
        findsOneWidget,
      );
    });

    shellTest('an expense added by hand reads as yours', (tester) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(48600),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'Food',
          category: 'food',
        ),
      ))!;
      await pumpApp(tester, engine, initialLocation: '/txn/$id');
      expect(find.text('Added by you'), findsOneWidget);
      expect(find.text('Food'), findsWidgets);
      expect(find.byIcon(Icons.edit_note_rounded), findsOneWidget);
      expect(find.text('Method'), findsNothing);
      expect(find.text('Paid from'), findsNothing);
    });

    shellTest('dismissing the category picker stores nothing', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.text('Change category'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect((await tester.runAsync(engine.rules))!, isEmpty);
    });

    shellTest('Split this opens the split screen with this payment', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.text('Split this'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
      // Prefilled with this payment's amount and payee.
      final page = tester.widget<NewSplitPage>(find.byType(NewSplitPage));
      expect(page.args.paise, 149900);
      expect(page.args.note, isNotEmpty);
    });

    shellTest('the More sheet lists the actions and runs them', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      expect(find.text('More'), findsOneWidget);
      await tester.tap(find.text('Change category').last);
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      await tester.tap(find.text('Food'));
      await tester.pumpAndSettle();
      expect((await tester.runAsync(engine.rules))!.single.category, 'food');

      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Split this').last);
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
    });

    shellTest('dismissing the More sheet does nothing', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsNothing);
    });

    shellTest('a missing payment has no More menu', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/999');
      expect(find.byKey(const ValueKey('txn-more')), findsNothing);
      // The title stays centred: a same-size gap holds the menu's place.
      final title = tester.getCenter(find.text('Transaction'));
      expect(title.dx, moreOrLessEquals(390 / 2, epsilon: 0.5));
    });

    shellTest('details read in order for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      expect(find.bySemanticsLabel('minus 1,499.00 rupees'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Paid from')), findsOneWidget);
      handle.dispose();
    });
  });

  group('states', () {
    shellTest('an unknown id offers the way home', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/9999');
      expect(find.text('Transaction not found'), findsOneWidget);
      // The way home sits at the bottom, above the home indicator (34).
      expect(
        tester.getBottomLeft(find.text('Go home')).dy,
        greaterThan(844 - 34 - Space.s16 - Sizes.button),
      );
      await tester.tap(find.text('Go home'));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('loading', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        reducedMotion: true,
        overrides: [ledgerProvider.overrideWith((ref) => const Stream.empty())],
      );
      expect(find.text('Loading your transactions'), findsOneWidget);
      expect(find.byType(BackButton), findsOneWidget);
    });

    shellTest('error offers a retry that reloads', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      var calls = 0;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/3',
        overrides: [
          ledgerProvider.overrideWith(
            (ref) => calls++ == 0
                ? Stream.error(StateError('boom'))
                : engine.watchLedger(),
          ),
        ],
      );
      expect(find.text('Could not load your transactions'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('AMAZON PAY'), findsOneWidget);
    });
  });

  group('edge cases', () {
    final huge = entry(paise: 99999999999, counterparty: 'P' * 60);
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
              initialLocation: '/txn/1',
              overrides: [
                ledgerOf([huge]),
              ],
            );
            await tester.drag(
              find.byType(SingleChildScrollView),
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(find.text('Split this'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }

    shellTest('reduced motion shows everything at once', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/3',
        reducedMotion: true,
      );
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(find.text('Bank SMS, read on this phone'), findsOneWidget);
    });
  });
}
