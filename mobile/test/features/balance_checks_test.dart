import '../support/entries.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/features/profile/ledger_insights.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy/widgets/asking_card.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/profile_harness.dart' show settleReal;
import '../support/shell_harness.dart';

final _now = DateTime.utc(2026, 12, 9, 6);

IncomingSms _credit(int rupees, int balance, DateTime at, String acct) =>
    IncomingSms(
      sender: 'VM-CANBNK',
      body: RawText(
        'An amount of INR $rupees.00 has been CREDITED to your account '
        'XXX$acct on ${at.day}/12/2026.Total Avail.bal INR $balance.00.'
        '- Canara Bank',
      ),
      receivedAt: at,
    );

IncomingSms _debit(int rupees, int balance, DateTime at, String acct) =>
    IncomingSms(
      sender: 'VM-CANBNK',
      body: RawText(
        'An amount of INR $rupees.00 has been DEBITED to your account '
        'XXX$acct on ${at.day}/12/2026. Total Avail.bal INR $balance.00. '
        'Dial 1930 to report cyber fraud- Canara Bank',
      ),
      receivedAt: at,
    );

// 15:10 IST on 5 Dec and 09:02 IST on 6 Dec.
final _first = DateTime.utc(2026, 12, 5, 9, 40);
final _second = DateTime.utc(2026, 12, 6, 3, 32);

/// A missed credit of 480 rupees on account 1234.
final _credited = [
  _credit(10000, 10000, _first, '1234'),
  _debit(500, 9980, _second, '1234'),
];

/// A missed debit of 500 rupees on account 5678, seen a day later.
final _spent = [
  _credit(10000, 10000, _first.add(const Duration(days: 1)), '5678'),
  _debit(500, 9000, _second.add(const Duration(days: 1)), '5678'),
];

const _receivedCopy = 'Came in without a message';
const _spentCopy = 'Went out without a message';
const _window = 'Between 5 Dec, 3:10 pm and 6 Dec, 9:02 am';

final _add = find.byKey(const ValueKey('ask-add'));
final _pageAdd = find.byKey(const ValueKey('gap-add'));
final _homeNotNow = find.byKey(const ValueKey('ask-not-now'));
final _notNow = find.text('Not now');

/// Home asks payments first: "Later" until the gap card is on top.
Future<void> _reachGap(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    final cards = find.byType(AskingCard);
    // Large text on a small phone leaves the stack below the fold.
    for (var y = 0; y < 8 && cards.evaluate().isEmpty; y++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    if (cards.evaluate().isEmpty) return;
    // The deck paints the top card last.
    if (tester.widget<AskingCard>(cards.last).title.contains('message')) return;
    await tester.ensureVisible(cards.last);
    await tester.pumpAndSettle();
    await tester.flingFrom(
      tester.getTopLeft(cards.last) + const Offset(Space.s32, Space.s32),
      const Offset(-300, 0),
      2000,
    );
    await settleReal(tester);
  }
}

Future<FincyEngine> _open(
  WidgetTester tester,
  List<IncomingSms> messages, {
  String location = '/home',
  double textScale = 1,
  Size size = const Size(390, 844),
  bool hideAmounts = false,
}) async {
  final engine = await openEngine(tester, messages: messages);
  final keys = MemoryKeyStore();
  if (hideAmounts) keys.values['mask_amounts'] = 'on'.codeUnits;
  await pumpApp(
    tester,
    engine,
    keys: keys,
    now: _now,
    initialLocation: location,
    textScale: textScale,
    size: size,
  );
  await settleReal(tester);
  if (location == '/home') await _reachGap(tester);
  return engine;
}

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  test('account balances that cannot be read are not tried again', () async {
    var reads = 0;
    final container = ProviderContainer(
      overrides: [
        ledgerProvider.overrideWith(
          (ref) => const Stream<List<LedgerEntry>>.empty(),
        ),
        engineProvider.overrideWith((ref) {
          reads++;
          throw StateError('no');
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(accountBalancesProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(container.read(accountBalancesProvider).hasError, isTrue);
    expect(reads, 1);
  });

  group('Home notice', () {
    shellTest('shows the newest gap with Add it and Not now', (tester) async {
      await _open(tester, _credited);
      expect(find.text(_receivedCopy), findsOneWidget);
      expect(find.text(_window), findsOneWidget);
      expect(_add, findsOneWidget);
      expect(_homeNotNow, findsOneWidget);
    });

    shellTest('no gap, no notice', (tester) async {
      await _open(tester, [_credit(10000, 10000, _first, '1234')]);
      expect(_add, findsNothing);
    });

    shellTest('Add it opens Add prefilled', (tester) async {
      await _open(tester, _credited);
      await tester.ensureVisible(_add);
      await tester.pumpAndSettle();
      await tester.tap(_add);
      await settleReal(tester);
      expect(find.byType(AddExpensePage), findsOneWidget);
      final page = tester.widget<AddExpensePage>(find.byType(AddExpensePage));
      expect(page.prefill.direction, Direction.credit);
      expect(page.prefill.amount, const Paise(48000));
      expect(page.prefill.at, _second);
      expect(page.prefill.bank, 'Canara');
      expect(page.prefill.acct, '1234');
    });

    shellTest('saving what Add it opened closes the gap', (tester) async {
      final engine = await _open(tester, _credited);
      await tester.ensureVisible(_add);
      await tester.pumpAndSettle();
      await tester.tap(_add);
      await settleReal(tester);
      await tester.tap(find.byKey(const ValueKey('add-save')));
      await settleReal(tester);
      expect(
        await tester.runAsync(() => engine.balanceGaps(now: _now)),
        isEmpty,
      );
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.firstWhere((e) => e.bank == 'Canara' && e.isManual);
      expect(entry.accountLast4, '1234');
      expect(entry.direction, Direction.credit);
      expect(entry.amount, const Paise(48000));
      // Back on Home, the notice is gone.
      expect(find.text(_receivedCopy), findsNothing);
      expect(_add, findsNothing);
    });

    shellTest('Hide amounts on Home masks the amount in the notice', (
      tester,
    ) async {
      await _open(tester, _credited, hideAmounts: true);
      expect(
        find.descendant(
          of: find.byType(AskFigure),
          matching: find.text('₹ ••••').hitTestable(),
        ),
        findsOneWidget,
      );
      expect(find.text('₹480'), findsNothing);
      expect(_add, findsOneWidget);
    });

    shellTest('Not now hides it for good', (tester) async {
      final engine = await _open(tester, _credited);
      await tester.ensureVisible(_homeNotNow);
      await tester.pumpAndSettle();
      await tester.tap(_homeNotNow);
      await settleReal(tester);
      expect(find.text(_receivedCopy), findsNothing);
      expect(
        await tester.runAsync(() => engine.balanceGaps(now: _now)),
        isEmpty,
      );
    });

    shellTest('with 2 gaps Home shows only the newest, with no link', (
      tester,
    ) async {
      await _open(tester, [..._credited, ..._spent]);
      expect(find.text(_spentCopy), findsOneWidget);
      expect(find.text(_receivedCopy), findsNothing);
      expect(_add, findsOneWidget);
    });

    shellTest('text scale 2.0 on a small phone', (tester) async {
      await _open(
        tester,
        [..._credited, ..._spent],
        textScale: 2,
        size: smallPhone,
      );
      expect(_add, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Balance checks page', () {
    shellTest('shows the newest gap with Add, Not now and Import statement', (
      tester,
    ) async {
      await _open(tester, [
        ..._credited,
        ..._spent,
      ], location: '/balance-checks');
      expect(find.text('Balance checks'), findsOneWidget);
      expect(find.text('+₹480'), findsNothing);
      expect(find.text('−₹500'), findsOneWidget);
      expect(find.text('Canara ••5678'), findsOneWidget);
      expect(find.text('Add ₹500'), findsOneWidget);
      expect(_notNow, findsOneWidget);
      expect(find.text('Import statement'), findsOneWidget);
    });

    shellTest('Not now removes one row; an empty page says so', (tester) async {
      await _open(tester, _credited, location: '/balance-checks');
      await tester.tap(_notNow);
      await settleReal(tester);
      expect(find.text('Nothing to check'), findsOneWidget);
      // The newest balance that account's messages named.
      expect(find.text('₹9,980'), findsOneWidget);
    });

    shellTest('an account with no balance says so', (tester) async {
      await _open(tester, [
        IncomingSms(
          sender: 'VM-CANBNK',
          body: RawText(
            'An amount of INR 200.00 has been DEBITED to your account '
            'XXX4321 on 5/12/2026. Dial 1930 to report cyber fraud- Canara Bank',
          ),
          receivedAt: _first,
        ),
      ], location: '/balance-checks');
      expect(find.text('No balance in its messages'), findsOneWidget);
    });

    shellTest('Add it opens Add prefilled with a spend', (tester) async {
      await _open(tester, _spent, location: '/balance-checks');
      await tester.tap(_pageAdd);
      await settleReal(tester);
      final page = tester.widget<AddExpensePage>(find.byType(AddExpensePage));
      expect(page.prefill.amount, const Paise(50000));
    });

    shellTest('Import statement opens the statement import page', (
      tester,
    ) async {
      await _open(tester, _credited, location: '/balance-checks');
      await tester.tap(find.text('Import statement'));
      await settleReal(tester);
      expect(find.text('Choose PDF'), findsOneWidget);
    });

    shellTest('a failed read shows an error with Try again', (tester) async {
      final engine = await openEngine(tester);
      var fail = true;
      await pumpApp(
        tester,
        engine,
        now: _now,
        initialLocation: '/balance-checks',
        overrides: [
          balanceGapsProvider.overrideWith(
            (ref) async => fail ? throw StateError('no') : <BalanceGap>[],
          ),
        ],
      );
      await settleReal(tester);
      expect(find.text('Try again'), findsOneWidget);
      fail = false;
      await tester.tap(find.text('Try again'));
      await settleReal(tester);
      expect(find.text('Nothing to check'), findsOneWidget);
    });

    shellTest('a gap from another year shows the year', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        now: _now,
        initialLocation: '/balance-checks',
        overrides: [
          balanceGapsProvider.overrideWith(
            (ref) async => [
              BalanceGap(
                bank: 'Canara',
                accountLast4: '1234',
                amount: const Paise(48000),
                direction: Direction.credit,
                from: DateTime.utc(2025, 12, 5, 9, 40),
                to: DateTime.utc(2025, 12, 6, 3, 32),
                fromEventId: 1,
                toEventId: 2,
              ),
            ],
          ),
        ],
      );
      await settleReal(tester);
      expect(
        find.text('Between 5 Dec 2025, 3:10 pm and 6 Dec 2025, 9:02 am'),
        findsOneWidget,
      );
    });

    shellTest('text scale 2.0 on a small phone', (tester) async {
      await _open(
        tester,
        [..._credited, ..._spent],
        location: '/balance-checks',
        textScale: 2,
        size: smallPhone,
      );
      expect(_pageAdd, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    shellTest('an edited amount is what Add carries', (tester) async {
      await _open(tester, _credited, location: '/balance-checks');
      await tester.tap(find.byKey(const ValueKey('gap-edit')));
      await settleReal(tester);
      expect(find.text('Calculator'), findsOneWidget);
      await tester.tap(find.text('1'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('amount-done')));
      await settleReal(tester);
      expect(find.text('+₹1'), findsOneWidget);
      await tester.tap(_pageAdd);
      await settleReal(tester);
      final page = tester.widget<AddExpensePage>(find.byType(AddExpensePage));
      expect(page.prefill.amount, const Paise(100));
    });
  });

  group('search', () {
    for (final count in [7, 8]) {
      shellTest('$count gaps: a search field from 8 on', (tester) async {
        final engine = await openEngine(tester);
        await pumpApp(
          tester,
          engine,
          now: _now,
          size: const Size(390, 6000),
          initialLocation: '/balance-checks',
          overrides: [
            balanceGapsProvider.overrideWith(
              (ref) => [
                for (var i = 1; i <= count; i++)
                  BalanceGap(
                    bank: 'Canara',
                    accountLast4: '000$i',
                    amount: Paise(i * 10000),
                    direction: i.isEven ? Direction.credit : Direction.debit,
                    from: _first,
                    to: _second,
                    fromEventId: i,
                    toEventId: i + 100,
                  ),
              ],
            ),
          ],
        );
        await settleReal(tester);
        if (count < 8) {
          expect(_field, findsNothing);
          return;
        }
        await tester.enterText(_field, '0003');
        await settleReal(tester);
        expect(find.byKey(const ValueKey('gap-3-103')), findsOneWidget);
        expect(find.byKey(const ValueKey('gap-4-104')), findsNothing);
        await tester.enterText(_field, 'zzzz');
        await settleReal(tester);
        expect(_none, findsOneWidget);
      });
    }
  });

  shellTest('Balance checks lists the accounts Bank accounts lists', (
    tester,
  ) async {
    final ledger = [
      entry(id: 1, last4: '2773'),
      entry(id: 2, last4: '773'),
      entry(id: 3, last4: null),
      entry(id: 4, bank: 'SBI', last4: '2773'),
      entry(id: 5, bank: 'ICICI', last4: '1555'),
      entry(id: 6, bank: 'ICICI', last4: '2555'),
    ];
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      reducedMotion: true,
      size: const Size(390, 2000),
      initialLocation: Routes.balanceChecks,
      overrides: [
        ledgerOf(ledger),
        balanceGapsProvider.overrideWith((ref) async => const []),
        accountBalancesProvider.overrideWith(
          (ref) async => const {
            ('HDFC', '2773'): Paise(100),
            // The newer mask of the same account.
            ('HDFC', '773'): Paise(200),
            // Fits both ICICI accounts, so neither.
            ('ICICI', '555'): Paise(300),
          },
        ),
      ],
    );
    final rows = find.byWidgetPredicate(
      (w) => '${w.key}'.contains('account-'),
    );
    expect(rows, findsNWidgets(bankAccounts(ledger).length));
    expect(find.text('HDFC ••2773'), findsOneWidget);
    expect(find.text('HDFC ••773'), findsNothing);
    expect(find.text('₹2'), findsOneWidget);
    expect(find.text('₹3'), findsNothing);
  });
}
