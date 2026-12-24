import 'dart:async';

import 'package:fincy/widgets/amount_text.dart';
import 'package:fincy/features/transaction/txn_tile.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/transaction/entry_display.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/features/splits/split_detail_sheet.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/transaction/payment_silk.dart';
import 'package:fincy/features/transaction/transaction_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:fincy/platform/contract.g.dart' show FincyHostApi;

import '../support/entries.dart';
import '../support/fake_host_api.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';
import '../support/pick_just.dart';

Finder _rich(String text) => find.text(text, findRichText: true);

/// What the user decided, as `kind=value` strings.
Future<List<String>> _decisions(WidgetTester tester, FincyEngine engine) async {
  final rows = (await tester.runAsync(
    () => engine.database
        .customSelect('SELECT txn_id, kind, value FROM user_decisions')
        .get(),
  ))!;
  return [
    for (final r in rows)
      '${r.read<int>('txn_id')}:${r.read<String>('kind')}='
          '${r.read<String>('value')}',
  ];
}

Future<FincyEngine> _open(
  WidgetTester tester,
  List<LedgerEntry> entries, {
  String location = '/txn/1',
  List<PatternCandidate> patterns = const [],
}) async {
  final engine = await openEngine(tester);
  await pumpApp(
    tester,
    engine,
    initialLocation: location,
    overrides: <Override>[
      ledgerOf(entries),
      patternsProvider.overrideWith((ref) => Stream.value(patterns)),
    ],
  );
  return engine;
}

Future<void> _openMore(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('txn-more')));
  await tester.pumpAndSettle();
}

class _CancelFails extends FakeHostApi {
  @override
  Future<void> cancelPaymentAlerts(List<int> txnIds) async =>
      throw StateError('cancel');
}

void main() {
  group('content', () {
    shellTest('a spend shows bank, last four, IST time and source', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      expect(find.text('AMAZON PAY'), findsOneWidget);
      expect(_rich('₹1,499'), findsOneWidget);
      expect(find.byKey(const ValueKey('txn-category')), findsOneWidget);
      expect(find.text('Paid from'), findsOneWidget);
      expect(find.text('ICICI ••9012'), findsOneWidget);
      expect(find.text('UPI'), findsOneWidget);
      // 2026-12-08 00:00 UTC is 5:30 am in India.
      expect(find.text('8 Dec 2026, 5:30 am'), findsOneWidget);
      expect(find.text('Bank SMS, read on this phone'), findsOneWidget);
      expect(find.text('To AMAZON PAY this month'), findsOneWidget);
      expect(find.text('₹1,499 · 1 payment'), findsOneWidget);
    });

    shellTest('income shows a plus and the UPI id', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/4');
      expect(find.text('rahul.k@okicici'), findsOneWidget);
      expect(_rich('+₹1,00,000'), findsOneWidget);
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
      expect(find.text('Payment · HDFC'), findsOneWidget);
      expect(find.text('Needs review'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(find.text('HDFC'), findsOneWidget);
      expect(find.text('Other'), findsOneWidget);
      expect(find.textContaining('this month'), findsNothing);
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
      expect(find.text('To Swiggy in November'), findsOneWidget);
      expect(find.text('₹1,100 · 6 payments'), findsOneWidget);
    });

    shellTest('Change category stores a user rule for the payee', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      // The payment line shows the amount in rupees.
      expect(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.textContaining('−₹1,499 · '),
        ),
        findsOneWidget,
      );
      await pickJust(tester, 'groceries');
      await tester.pumpAndSettle();
      final rules = (await tester.runAsync(engine.rules))!;
      expect(rules, hasLength(1));
      expect(rules.single.category, 'groceries');
      expect(rules.single.source, 'you');
      expect(find.text('Choose a category'), findsNothing);
      expect(find.textContaining('are now Groceries'), findsOneWidget);
      // The pinned buttons rise above the confirmation, which never covers
      // them.
      final snack = tester.getRect(
        find
            .descendant(
              of: find.byType(SnackBar),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('txn-category'))).bottom,
        lessThanOrEqualTo(snack.top),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('txn-split'))).bottom,
        lessThanOrEqualTo(snack.top),
      );
    });

    for (final (scope, always) in [('always', true), ('once', false)]) {
      shellTest('Undo takes a category change back ($scope)', (tester) async {
        final engine = await openEngine(tester, messages: sampleMessages);
        await pumpApp(tester, engine, initialLocation: '/txn/3');
        final before = await _decisions(tester, engine);
        await tester.tap(find.byKey(const ValueKey('txn-category')));
        await tester.pumpAndSettle();
        if (!always) {
          await tester.ensureVisible(find.byKey(const ValueKey('cat-scope')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const ValueKey('cat-scope')));
          await tester.pumpAndSettle();
        }
        await pickJust(tester, 'groceries');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Undo'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 300)),
        );
        await tester.pumpAndSettle();
        expect((await tester.runAsync(engine.rules))!, isEmpty);
        expect(await _decisions(tester, engine), before);
      });
    }

    shellTest('a payment with no payee or UPI ID changes only itself', (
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
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      // Nothing to remember: no scope choice, only a note.
      expect(find.textContaining('Remember for'), findsNothing);
      expect(
        find.text('This payment has no payee, so only this payment changes.'),
        findsOneWidget,
      );
      await pickJust(tester, 'food');
      await tester.pumpAndSettle();
      expect(await _decisions(tester, engine), ['1:category=food']);
      expect((await tester.runAsync(engine.rules))!, isEmpty);
      expect(find.textContaining('This payment is now Food'), findsOneWidget);
    });

    shellTest('the category sheet shows the payment and its category', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: unbrandedMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(
        find.text('For LOCAL SHOP · −₹1,499 · 8 Dec 2026'),
        findsOneWidget,
      );
      expect(find.textContaining('Every payment to'), findsOneWidget);
      // Unsorted with a guess: the guess is offered and marked, not "Other".
      expect(find.byKey(const ValueKey('cat-guess')), findsOneWidget);
      expect(find.byKey(const ValueKey('cat-selected')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('cat-other')),
          matching: find.byKey(const ValueKey('cat-selected')),
        ),
        findsNothing,
      );
    });

    shellTest('a category that cannot be saved says so', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE category_rules'),
      );
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      await pickJust(tester, 'groceries');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Could not save the category. Try again.'),
        findsOneWidget,
      );
    });

    shellTest('a payment a bank statement added reads as the statement', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final reading = StatementReading(
        bankId: 'canara',
        accountLast4: '1234',
        from: DateTime.utc(2026, 12, 8),
        to: DateTime.utc(2026, 12, 8),
        rows: [
          StatementRow(
            day: DateTime.utc(2026, 12, 8),
            amount: const Paise(48600),
            direction: Direction.debit,
            balance: const Paise(900000),
            payee: null,
            reference: null,
            positionInDay: 0,
          ),
        ],
        unreadable: 0,
      );
      final added = await tester.runAsync(
        () => engine.importStatement(
          reading,
          bank: 'Canara',
          accountLast4: '1234',
        ),
      );
      expect(added, 1);
      await pumpApp(tester, engine, initialLocation: '/txn/1');
      expect(find.text('Bank statement'), findsOneWidget);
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
      expect(find.text('Method'), findsNothing);
      expect(find.text('Paid from'), findsNothing);
    });

    shellTest('dismissing the category picker stores nothing', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-category')));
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
      await tester.tap(find.byKey(const ValueKey('txn-split')));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
      // Prefilled with this payment's amount and payee.
      final page = tester.widget<SplitForm>(find.byType(SplitForm));
      expect(page.args.paise, 149900);
      expect(page.args.note, isNotEmpty);
      expect(page.args.txnId, 3);
    });

    shellTest('the More sheet lists the actions and runs them', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      expect(find.text('More'), findsOneWidget);
      // The payment heads the sheet, over the main actions as tiles.
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.byType(TxnTile)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: find.byType(AmountText)),
        findsOneWidget,
      );
      // Its details are the page underneath.
      await tester.tap(
        find.descendant(of: sheet, matching: find.byType(TxnTile)),
      );
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Change category').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('cat-open-payment')));
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.text('Choose a category'), findsOneWidget);
      await pickJust(tester, 'food');
      await tester.pumpAndSettle();
      expect((await tester.runAsync(engine.rules))!.single.category, 'food');

      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Split this').last);
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
    });

    shellTest('More takes out a counted payment that is not one', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await _openMore(tester);
      await tester.tap(find.text('Not a payment'));
      await tester.pumpAndSettle();
      expect(
        find.text('Fincy leaves this out of your totals.'),
        findsOneWidget,
      );
      expect(await _decisions(tester, engine), contains('3:exclude=true'));
      // It is out already: the menu no longer offers it.
      await _openMore(tester);
      expect(find.byIcon(Icons.money_off_rounded), findsNothing);
    });

    shellTest('dismissing the More sheet does nothing', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await tester.tap(find.byKey(const ValueKey('txn-more')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsNothing);
    });

    shellTest('Note writes, changes and removes a note on a bank payment', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      Future<void> write(String words) async {
        final note = find.byKey(const ValueKey('txn-add-note'));
        await tester.ensureVisible(note);
        await tester.pumpAndSettle();
        await tester.tap(note);
        await tester.pumpAndSettle();
        // The bank named the payment: only the note is the user's.
        expect(find.byKey(const ValueKey('add-name')), findsNothing);
        await tester.enterText(find.byKey(const ValueKey('add-note')), words);
        await tester.tap(find.byKey(const ValueKey('add-details-done')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pumpAndSettle();
      }

      await write('for the trip');
      expect(find.text('for the trip'), findsOneWidget);
      await write('');
      expect(find.text('for the trip'), findsNothing);

      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE user_decisions'),
      );
      await write('lost');
      expect(find.text('Could not save the note. Try again.'), findsOneWidget);
    });

    shellTest('the silk stays while the sheet slides over it', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/3',
        size: smallPhone,
      );
      final before = tester.getTopLeft(find.byType(PaymentSilk));
      final rows = tester.getTopLeft(find.text('Source')).dy;
      await tester.drag(find.byType(PaymentSilk), const Offset(0, -150));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byType(PaymentSilk)), before);
      expect(tester.getTopLeft(find.text('Source')).dy, lessThan(rows));
      // It is under the status bar.
      expect(before, Offset.zero);
    });

    shellTest('a missing payment has no More menu', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/999');
      expect(find.byKey(const ValueKey('txn-more')), findsNothing);
      // The title stays centred: a same-size gap holds the menu's place.
      final title = tester.getCenter(find.text('Payment'));
      expect(title.dx, moreOrLessEquals(390 / 2, epsilon: 0.5));
    });

    shellTest('details read in order for screen readers', (tester) async {
      final handle = tester.ensureSemantics();
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      expect(find.bySemanticsLabel('minus 1,499 rupees'), findsOneWidget);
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

  group('income guess (#173)', () {
    LedgerEntry unsorted({String? payer = 'ACME TECH SOLUTIONS PVT LTD'}) =>
        entry(
          id: 4,
          direction: Direction.credit,
          category: 'other_income',
          counterparty: payer,
        );
    final yes = find.byKey(const ValueKey('guess-yes'));

    shellTest('a company credit shows Looks like Salary with Yes', (
      tester,
    ) async {
      await _open(tester, [unsorted()], location: '/txn/4');
      expect(find.text('Looks like Salary'), findsOneWidget);
      expect(yes, findsOneWidget);
    });

    shellTest('Yes sets the category, says so, and the CTA goes', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [
          fixtureSms(
            'hdfc_upi_credit',
            rename: {'rahul.k@okicici': '9876543210@ybl'},
          ),
        ],
      );
      await pumpApp(tester, engine, initialLocation: '/txn/1');
      expect(find.text('Looks like From friends & family'), findsOneWidget);
      await tester.tap(yes);
      await tester.pumpAndSettle();
      expect(await _decisions(tester, engine), ['1:category=from_people']);
      expect(
        find.text('Saved. This payment is now From friends & family.'),
        findsOneWidget,
      );
      expect(yes, findsNothing);
      expect(find.textContaining('Looks like'), findsNothing);
      expect(find.text('From friends & family'), findsOneWidget);
    });

    shellTest('a sorted credit shows its category and no pill', (tester) async {
      await _open(tester, [
        entry(
          id: 4,
          direction: Direction.credit,
          category: 'salary',
          categorySource: CategorySource.userTxn,
        ),
      ], location: '/txn/4');
      expect(find.text('Salary'), findsOneWidget);
      expect(find.textContaining('Looks like'), findsNothing);
      expect(yes, findsNothing);
    });

    shellTest('no guess shows Other income and no Yes', (tester) async {
      await _open(tester, [unsorted(payer: null)], location: '/txn/4');
      expect(find.text('Other income'), findsOneWidget);
      expect(yes, findsNothing);
    });

    shellTest('the pills wrap at 320 dp and 1.5 text scale', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        textScale: 1.5,
        size: smallPhone,
        initialLocation: '/txn/4',
        overrides: [
          ledgerOf([unsorted()]),
        ],
      );
      expect(find.text('Looks like Salary'), findsOneWidget);
      expect(yes, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('what the page offers', () {
    final split = find.byKey(const ValueKey('txn-split'));

    shellTest('money received has no split, on the page or in More', (
      tester,
    ) async {
      await _open(tester, [entry(direction: Direction.credit)]);
      expect(split, findsNothing);
      expect(find.text('From Swiggy this month'), findsOneWidget);
      await _openMore(tester);
      expect(split, findsNothing);
    });

    shellTest('a split payment offers Open split', (tester) async {
      await _open(tester, [entry(splitId: 's1')]);
      expect(tester.widget<RoundAction>(split).label, 'Open split');
      await _openMore(tester);
      expect(find.text('Open split'), findsOneWidget);
    });

    shellTest('a transfer has no category to change, and no bar', (
      tester,
    ) async {
      await _open(tester, [
        entry(
          ledgerClass: LedgerClass.transfer,
          transfer: TransferKind.cardBill,
        ),
      ]);
      expect(find.text('Change category'), findsNothing);
      expect(split, findsNothing);
      expect(find.textContaining('this month'), findsNothing);
      await _openMore(tester);
      expect(find.text('Change category'), findsNothing);
      expect(find.text('Not a card bill'), findsOneWidget);
      expect(find.text('Not a self-transfer'), findsNothing);
    });

    shellTest('a clubbed payment has no payee card', (tester) async {
      await _open(tester, [
        entry(
          groupStatus: GroupStatus.clubbed,
          groupRole: GroupRole.anchor,
          groupId: 7,
        ),
      ]);
      expect(find.textContaining('this month'), findsNothing);
      expect(split, findsNothing);
    });

    for (final (direction, words) in [
      (Direction.debit, 'spent'),
      (Direction.credit, 'received'),
    ]) {
      shellTest('a held guess with no payee names none ($words)', (
        tester,
      ) async {
        await _open(tester, [
          entry(
            direction: direction,
            counterparty: null,
            ledgerClass: LedgerClass.needsReview,
            unsure: true,
          ),
        ]);
        expect(
          find.text('Fincy read this as money $words: ₹486.'),
          findsOneWidget,
        );
      });
    }

    shellTest('a month of another year says the year', (tester) async {
      await _open(tester, [
        entry(direction: Direction.credit, at: DateTime.utc(2025, 11, 5, 6)),
      ]);
      expect(find.text('From Swiggy in November 2025'), findsOneWidget);
    });

    shellTest('a hand-added entry says why only it changes', (tester) async {
      await _open(tester, [entry(bank: manualBank, channels: const {})]);
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(
        find.text('You added this yourself, so only this entry changes.'),
        findsOneWidget,
      );
    });

    test('a row turned off says Not a payment', () async {
      final l10n = await AppLocalizations.delegate.load(const Locale('en'));
      final off = entry(ledgerClass: LedgerClass.needsReview, excluded: true);
      expect(off.typeLabel(l10n), 'Not a payment');
      expect(
        entry(ledgerClass: LedgerClass.needsReview).typeLabel(l10n),
        'Check this',
      );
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
              find.byType(SingleChildScrollView).first,
              const Offset(0, -2000),
            );
            await tester.pumpAndSettle();
            expect(find.byKey(const ValueKey('txn-split')), findsOneWidget);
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

    group('transfers and unsure', () {
      shellTest('a self-transfer is labelled, signless and has no category', (
        tester,
      ) async {
        await _open(tester, [
          entry(
            ledgerClass: LedgerClass.transfer,
            transfer: TransferKind.pair,
            unsure: true,
          ),
        ]);
        expect(find.text('Self-transfer'), findsOneWidget);
        expect(find.text('Type'), findsOneWidget);
        expect(find.text('Needs review'), findsNothing);
        expect(find.text('Other'), findsNothing);
        expect(_rich('₹486'), findsOneWidget);
        // Unsure shows for spend and income only.
        expect(find.text("Fincy isn't sure it read this right"), findsNothing);
      });

      shellTest('a card bill says Card bill', (tester) async {
        await _open(tester, [
          entry(
            ledgerClass: LedgerClass.transfer,
            transfer: TransferKind.cardBill,
          ),
        ]);
        expect(find.text('Card bill'), findsOneWidget);
        expect(find.text('Self-transfer'), findsNothing);
      });

      shellTest('Not a self-transfer stores the user decision', (tester) async {
        final engine = await _open(tester, [
          entry(
            ledgerClass: LedgerClass.transfer,
            transfer: TransferKind.ownName,
          ),
        ]);
        await _openMore(tester);
        expect(find.text('Mark as self-transfer'), findsNothing);
        expect(find.text('Looks right'), findsNothing);
        await tester.tap(find.text('Not a self-transfer'));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:transfer=false']);
      });

      shellTest('Mark as self-transfer from the More sheet', (tester) async {
        final engine = await _open(tester, [entry()]);
        await _openMore(tester);
        expect(find.text('Not a self-transfer'), findsNothing);
        await tester.tap(find.text('Mark as self-transfer'));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:transfer=true']);
      });

      shellTest('an unsure payment offers Looks right and Fix', (tester) async {
        final engine = await _open(tester, [entry(unsure: true)]);
        expect(
          find.text("Fincy isn't sure it read this right"),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('txn-fix')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('txn-fix')));
        await tester.pumpAndSettle();
        expect(find.text('Choose a category'), findsOneWidget);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('txn-looks-right')));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:looksRight=true']);
      });

      shellTest('Fix works on an unsure payment that has no payee', (
        tester,
      ) async {
        final engine = await _open(tester, [
          entry(unsure: true, counterparty: null),
        ]);
        await tester.tap(find.byKey(const ValueKey('txn-fix')));
        await tester.pumpAndSettle();
        await pickJust(tester, 'food');
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:category=food']);
      });

      shellTest(
        'a guess held in review shows the unsure card and Looks right',
        (tester) async {
          final engine = await _open(tester, [
            entry(ledgerClass: LedgerClass.needsReview, unsure: true),
          ]);
          expect(find.text('Needs review'), findsOneWidget);
          expect(
            find.text("Fincy isn't sure it read this right"),
            findsOneWidget,
          );
          await tester.tap(find.byKey(const ValueKey('txn-looks-right')));
          await tester.pumpAndSettle();
          expect(await _decisions(tester, engine), ['1:looksRight=true']);
        },
      );

      shellTest('a held spend guess says it read money spent', (tester) async {
        final engine = await _open(tester, [
          entry(ledgerClass: LedgerClass.needsReview, unsure: true),
        ]);
        expect(
          find.text('Fincy read this as money spent: ₹486 to Swiggy.'),
          findsOneWidget,
        );
        expect(find.text('Yes, I spent this'), findsOneWidget);
        expect(find.text('Looks right'), findsNothing);
        await tester.tap(find.text('Yes, I spent this'));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:looksRight=true']);
      });

      shellTest('a held credit guess says it read money received', (
        tester,
      ) async {
        final engine = await _open(tester, [
          entry(
            direction: Direction.credit,
            ledgerClass: LedgerClass.needsReview,
            unsure: true,
            counterparty: 'Asha Rao',
          ),
        ]);
        expect(
          find.text('Fincy read this as money received: ₹486 from Asha Rao.'),
          findsOneWidget,
        );
        expect(find.text('Yes, I received this'), findsOneWidget);
        await tester.tap(find.text('Yes, I received this'));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:looksRight=true']);
      });

      shellTest('a held credit guess is fixed with an income category', (
        tester,
      ) async {
        final engine = await _open(tester, [
          entry(
            direction: Direction.credit,
            ledgerClass: LedgerClass.needsReview,
            unsure: true,
            counterparty: 'ACME TECH SOLUTIONS PVT LTD',
          ),
        ]);
        await tester.tap(find.byKey(const ValueKey('txn-fix')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('cat-food')), findsNothing);
        expect(find.text("Fincy's guess"), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('cat-salary')));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), [
          '1:category=salary',
          '1:looksRight=true',
        ]);
        expect(
          find.text(
            'Saved. This payment is now Salary and counted in your totals.',
          ),
          findsOneWidget,
        );
      });

      shellTest('Fix on a held guess also confirms it and says so', (
        tester,
      ) async {
        final engine = await _open(tester, [
          entry(
            ledgerClass: LedgerClass.needsReview,
            unsure: true,
            counterparty: null,
          ),
        ]);
        await tester.tap(find.byKey(const ValueKey('txn-fix')));
        await tester.pumpAndSettle();
        await pickJust(tester, 'food');
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), [
          '1:category=food',
          '1:looksRight=true',
        ]);
        expect(
          find.text(
            'Saved. This payment is now Food and counted in your totals.',
          ),
          findsOneWidget,
        );
      });

      shellTest('a counted unsure guess has no direction sentence', (
        tester,
      ) async {
        await _open(tester, [entry(unsure: true)]);
        expect(find.byKey(const ValueKey('txn-held-reading')), findsNothing);
        expect(find.text('Looks right'), findsOneWidget);
      });

      shellTest('a row with no direction is not offered as unsure', (
        tester,
      ) async {
        await _open(tester, [
          entry(direction: Direction.unknown, unsure: true),
        ]);
        expect(find.text("Fincy isn't sure it read this right"), findsNothing);
      });

      shellTest('Not a payment stores the decision, Undo removes it', (
        tester,
      ) async {
        final engine = await _open(tester, [entry(unsure: true)]);
        await tester.tap(find.byKey(const ValueKey('txn-not-payment')));
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:exclude=true']);
      });

      shellTest('an excluded row says so and offers Undo', (tester) async {
        final engine = await _open(tester, [
          entry(ledgerClass: LedgerClass.needsReview, excluded: true),
        ]);
        expect(find.text('Not a payment'), findsOneWidget);
        expect(
          find.text('Fincy leaves this out of your totals.'),
          findsOneWidget,
        );
        expect(find.byKey(const ValueKey('txn-not-payment')), findsNothing);
        expect(find.text("Fincy isn't sure it read this right"), findsNothing);
        await tester.runAsync(
          () => engine.database.customStatement(
            "INSERT INTO user_decisions (txn_id, kind, value, decided_at) "
            "VALUES (1, 'exclude', 'true', 0)",
          ),
        );
        await tester.tap(find.byKey(const ValueKey('txn-not-payment-undo')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), isEmpty);
      });

      shellTest('Looks right is also in the More sheet', (tester) async {
        final engine = await _open(tester, [entry(unsure: true)]);
        await _openMore(tester);
        await tester.tap(find.text('Looks right').last);
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:looksRight=true']);
      });

      shellTest('a held guess confirms in the More sheet in words', (
        tester,
      ) async {
        final engine = await _open(tester, [
          entry(ledgerClass: LedgerClass.needsReview, unsure: true),
        ]);
        await _openMore(tester);
        expect(find.text('Looks right'), findsNothing);
        await tester.tap(find.text('Yes, I spent this').last);
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:looksRight=true']);
      });

      shellTest('a confirmed payment is no longer unsure', (tester) async {
        await _open(tester, [entry(unsure: true, looksRight: true)]);
        expect(find.text("Fincy isn't sure it read this right"), findsNothing);
        await _openMore(tester);
        expect(find.text('Looks right'), findsNothing);
      });

      shellTest('a decision that cannot be saved says so', (tester) async {
        final engine = await _open(tester, [entry()]);
        await tester.runAsync(
          () => engine.database.customStatement('DROP TABLE user_decisions'),
        );
        await _openMore(tester);
        await tester.tap(find.text('Mark as self-transfer'));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        expect(find.text('Could not save that. Try again.'), findsOneWidget);
      });

      shellTest('the detail shows why: merchant, pattern or your rule', (
        tester,
      ) async {
        await _open(tester, [
          entry(
            id: 1,
            category: 'food',
            categorySource: CategorySource.merchant,
            merchantName: 'Swiggy',
          ),
        ]);
        expect(find.text('Swiggy · Food'), findsOneWidget);
      });

      shellTest('the detail says a category came from the scan', (
        tester,
      ) async {
        await _open(tester, [
          entry(category: 'groceries', categorySource: CategorySource.scan),
        ]);
        expect(find.text('From your scan · Groceries'), findsOneWidget);
      });

      shellTest('the detail names the pattern behind the category', (
        tester,
      ) async {
        await _open(
          tester,
          [
            entry(
              category: 'transport',
              categorySource: CategorySource.pattern,
              patternId: 'rides:12345:8:2-6:',
            ),
          ],
          patterns: [
            const PatternCandidate(
              id: 'rides:12345:8:2-6:',
              kind: PatternKind.rides,
              rule: PatternRule(
                weekdays: {1, 2, 3, 4, 5},
                startHour: 8,
                endHour: 11,
                minPaise: 10000,
                maxPaise: 30000,
                scope: PayeeScope.newPayees,
              ),
              category: 'transport',
              status: PatternStatus.confirmed,
              evidence: 12,
              facts: {},
            ),
          ],
        );
        expect(find.text('Matches your weekday morning rides'), findsOneWidget);
      });

      shellTest('a payee pattern keeps the payee name\'s capitals', (
        tester,
      ) async {
        await _open(
          tester,
          [
            entry(
              category: 'food',
              categorySource: CategorySource.pattern,
              patternId: 'regularPayee:1',
            ),
          ],
          patterns: [
            const PatternCandidate(
              id: 'regularPayee:1',
              kind: PatternKind.regularPayee,
              rule: PatternRule(
                weekdays: {1, 2, 3, 4, 5},
                startHour: 12,
                endHour: 14,
                minPaise: 3000,
                maxPaise: 5000,
                scope: PayeeScope.onePayee,
                payeeKey: 'ramesh kumar',
                payeeName: 'Ramesh Kumar',
              ),
              category: 'food',
              status: PatternStatus.confirmed,
              evidence: 12,
              facts: {},
            ),
          ],
        );
        expect(
          find.text('Matches your regular payments to Ramesh Kumar'),
          findsOneWidget,
        );
      });

      shellTest('the detail says when the category is your rule', (
        tester,
      ) async {
        await _open(tester, [
          entry(category: 'food', categorySource: CategorySource.userRule),
        ]);
        expect(find.text('Your rule'), findsOneWidget);
      });

      shellTest('the detail says when the shop\'s name sorted it', (
        tester,
      ) async {
        await _open(tester, [
          entry(category: 'food', categorySource: CategorySource.keyword),
        ]);
        expect(find.text('Sorted from the shop\'s name'), findsOneWidget);
      });

      shellTest('the detail says when the category was learned', (
        tester,
      ) async {
        await _open(tester, [
          entry(category: 'food', categorySource: CategorySource.learned),
        ]);
        expect(find.text('Like other payees you put in Food'), findsOneWidget);
      });

      shellTest('no reason shows for a guess it cannot name', (tester) async {
        await _open(tester, [
          entry(categorySource: CategorySource.pattern, patternId: 'mystery:1'),
        ]);
        expect(find.textContaining('Matches your'), findsNothing);
      });

      shellTest("changing one payment's category affects only that payment", (
        tester,
      ) async {
        final engine = await _open(tester, [entry()]);
        await tester.tap(find.byKey(const ValueKey('txn-category')));
        await tester.pumpAndSettle();
        expect(find.text('Remember for Swiggy'), findsOneWidget);
        await tester.ensureVisible(find.byKey(const ValueKey('cat-scope')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cat-scope')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Only this payment changes'),
          findsOneWidget,
        );
        expect(find.textContaining('Every payment to'), findsNothing);
        await pickJust(tester, 'groceries');
        await tester.pumpAndSettle();
        expect(await _decisions(tester, engine), ['1:category=groceries']);
        expect((await tester.runAsync(engine.rules))!, isEmpty);
        expect(
          find.text('Saved. This payment is now Groceries.'),
          findsOneWidget,
        );
      });
    });
  });

  shellTest('"Always" also moves a payment sorted just this once before', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: sampleMessages);
    await pumpApp(tester, engine, initialLocation: '/txn/3');
    Future<void> pick(bool remember, String category) async {
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      if (!remember) {
        await tester.ensureVisible(find.byKey(const ValueKey('cat-scope')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('cat-scope')));
        await tester.pumpAndSettle();
      }
      await pickJust(tester, category.toLowerCase());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
    }

    await pick(false, 'Groceries');
    await pick(true, 'Shopping');
    expect(await _decisions(tester, engine), isEmpty);
    final rows = (await tester.runAsync(() => engine.watchLedger().first))!;
    expect(rows.firstWhere((e) => e.id == 3).category, 'shopping');
  });

  group('edit a hand-added entry\'s name and note', () {
    Future<(FincyEngine, int)> openManual(
      WidgetTester tester, {
      String label = 'Food',
      String? note,
    }) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(48600),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: label,
          category: 'food',
          note: note,
        ),
      ))!;
      await pumpApp(tester, engine, initialLocation: '/txn/$id');
      return (engine, id);
    }

    Future<void> openEdit(WidgetTester tester) async {
      await _openMore(tester);
      await tester.tap(find.text('Edit name and note'));
      await tester.pumpAndSettle();
    }

    String text(WidgetTester tester, String key) =>
        tester.widget<TextField>(find.byKey(ValueKey(key))).controller!.text;

    Future<LedgerEntry> saveAs(
      WidgetTester tester,
      FincyEngine engine, {
      required String name,
      required String note,
    }) async {
      await tester.enterText(find.byKey(const ValueKey('add-name')), name);
      await tester.enterText(find.byKey(const ValueKey('add-note')), note);
      await tester.tap(find.byKey(const ValueKey('add-details-done')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      return (await tester.runAsync(() => engine.watchLedger().first))!.single;
    }

    shellTest('the Note button opens the name and note', (tester) async {
      await openManual(tester);
      final note = find.byKey(const ValueKey('txn-add-note'));
      await tester.ensureVisible(note);
      await tester.pumpAndSettle();
      await tester.tap(note);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('add-name')), findsOneWidget);
    });

    shellTest('saves a new name and note', (tester) async {
      final (engine, _) = await openManual(tester);
      await openEdit(tester);
      // Titled by its category, so it has no name of its own yet.
      expect(text(tester, 'add-name'), '');
      final saved = await saveAs(
        tester,
        engine,
        name: 'Lunch',
        note: 'with Ravi',
      );
      expect(saved.counterparty, 'Lunch');
      expect(saved.note, 'with Ravi');
      expect(find.text('Lunch'), findsWidgets);
      expect(find.text('with Ravi'), findsOneWidget);
    });

    shellTest('an emptied name goes back to the category', (tester) async {
      final (engine, _) = await openManual(tester, label: 'Lunch', note: 'n');
      await openEdit(tester);
      expect(text(tester, 'add-name'), 'Lunch');
      expect(text(tester, 'add-note'), 'n');
      final saved = await saveAs(tester, engine, name: ' ', note: '');
      expect(saved.counterparty, 'Food');
      expect(saved.note, isNull);
    });

    shellTest('closing the sheet changes nothing', (tester) async {
      final (engine, _) = await openManual(tester, label: 'Lunch');
      await openEdit(tester);
      await tester.enterText(find.byKey(const ValueKey('add-name')), 'Other');
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      final rows = await tester.runAsync(() => engine.watchLedger().first);
      expect(rows!.single.counterparty, 'Lunch');
    });

    shellTest('a row the engine no longer has says it was not saved', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([entry(channels: const {})]),
        ],
      );
      await openEdit(tester);
      await tester.tap(find.byKey(const ValueKey('add-details-done')));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
    });

    shellTest('a message-made payment cannot be renamed', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await _openMore(tester);
      expect(find.text('Edit name and note'), findsNothing);
    });
  });

  group('delete a hand-added entry (#202)', () {
    Future<(FincyEngine, int)> openManual(
      WidgetTester tester, {
      List<Override> overrides = const [],
      FincyHostApi? host,
    }) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(48600),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'Food',
          category: 'food',
        ),
      ))!;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/$id',
        overrides: overrides,
        host: host,
      );
      return (engine, id);
    }

    Future<int> ledgerSize(WidgetTester tester, FincyEngine engine) async =>
        (await tester.runAsync(() => engine.watchLedger().first))!.length;

    Future<void> tapDelete(WidgetTester tester) async {
      await _openMore(tester);
      // The sheet scrolls: on a small phone the last row starts below the fold.
      await tester.ensureVisible(find.text('Delete entry'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete entry'));
      await tester.pumpAndSettle();
    }

    shellTest('More offers Delete entry for a hand-added entry only', (
      tester,
    ) async {
      await openManual(tester);
      await _openMore(tester);
      expect(find.text('Delete entry'), findsOneWidget);
    });

    shellTest('a changed category is for this entry only (#27)', (
      tester,
    ) async {
      final (engine, id) = await openManual(tester);
      await tester.tap(find.byKey(const ValueKey('txn-category')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Remember for'), findsNothing);
      await pickJust(tester, 'groceries');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final entries = await tester.runAsync(() => engine.watchLedger().first);
      expect(entries!.single.id, id);
      expect(entries.single.category, 'groceries');
      expect(await tester.runAsync(engine.rules), isEmpty);
    });

    shellTest('a message-made payment has no Delete entry', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      await pumpApp(tester, engine, initialLocation: '/txn/3');
      await _openMore(tester);
      expect(find.text('Mark as self-transfer'), findsOneWidget);
      expect(find.text('Delete entry'), findsNothing);
    });

    shellTest('confirming deletes it, leaves the page and says so', (
      tester,
    ) async {
      final (engine, _) = await openManual(tester);
      await tapDelete(tester);
      expect(find.text('Delete this entry?'), findsOneWidget);
      expect(
        find.text('This entry, from every screen and total'),
        findsOneWidget,
      );
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsNothing);
      expect(find.text('Entry deleted'), findsOneWidget);
      expect(await ledgerSize(tester, engine), 0);
    });

    shellTest('cancel keeps the entry', (tester) async {
      final (engine, _) = await openManual(tester);
      await tapDelete(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(TransactionPage), findsOneWidget);
      expect(find.text('Entry deleted'), findsNothing);
      expect(await ledgerSize(tester, engine), 1);
    });

    shellTest('an entry with a split asks to delete the split first', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(() async {
        final id = await engine.addManualExpense(
          amount: const Paise(100000),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'Dinner',
        );
        await engine.setSplitShare(id, splitId: 's1', myShare: Paise(20000));
        return id;
      }))!;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/$id',
        overrides: [
          splitDetailProvider.overrideWith(
            (ref, id) => Completer<Expense>().future,
          ),
        ],
      );
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete its split first'), findsOneWidget);
      expect(await ledgerSize(tester, engine), 1);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsNothing);
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      // The dialog's button, over the page's own.
      await tester.tap(find.text('Open split').last);
      await tester.pump(const Duration(seconds: 1));
      expect(
        tester.widget<SplitDetailSheet>(find.byType(SplitDetailSheet)).splitId,
        's1',
      );
      expect(await ledgerSize(tester, engine), 1);
    });

    shellTest('the split-first dialog scrolls at 320 x 568 and scale 2', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(() async {
        final id = await engine.addManualExpense(
          amount: const Paise(100000),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'Dinner',
        );
        await engine.setSplitShare(id, splitId: 's1', myShare: Paise(20000));
        return id;
      }))!;
      await pumpApp(
        tester,
        engine,
        textScale: 2,
        size: smallPhone,
        initialLocation: '/txn/$id',
      );
      await tapDelete(tester);
      await tester.ensureVisible(find.text('Delete'));
      await tester.pump();
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete its split first'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(SingleChildScrollView),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    shellTest('an entry settling up opens that settle-up instead', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final id = (await tester.runAsync(() async {
        final id = await engine.addManualIncome(
          amount: const Paise(82000),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'Rohan',
        );
        await engine.setSettlementLink(
          id,
          settlementId: 'st1',
          settled: const Paise(82000),
        );
        return id;
      }))!;
      await pumpApp(tester, engine, initialLocation: '/txn/$id');
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open split').last);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SplitDetailSheet), findsNothing);
      expect(await ledgerSize(tester, engine), 1);
    });

    shellTest('a row the engine no longer has is not deleted', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/1',
        overrides: [
          ledgerOf([entry(channels: const {})]),
        ],
      );
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      expect(find.text('Entry deleted'), findsNothing);
    });

    shellTest('deleting cancels the entry\'s payment alert', (tester) async {
      final host = FakeHostApi();
      final (_, id) = await openManual(tester, host: host);
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(host.alertCalls, contains('cancel:$id'));
    });

    shellTest('a failing alert cancel does not undo the delete', (
      tester,
    ) async {
      final host = _CancelFails();
      final (engine, _) = await openManual(tester, host: host);
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Entry deleted'), findsOneWidget);
      expect(await ledgerSize(tester, engine), 0);
    });

    shellTest('a delete that cannot be saved says so', (tester) async {
      final (engine, _) = await openManual(tester);
      await tester.runAsync(
        () => engine.database.customStatement('DROP TABLE txn_events'),
      );
      await tapDelete(tester);
      await tester.tap(find.text('Delete'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not save that. Try again.'), findsOneWidget);
      expect(find.text('Entry deleted'), findsNothing);
    });
  });
}
