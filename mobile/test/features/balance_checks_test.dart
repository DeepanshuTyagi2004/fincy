import 'package:fincy/features/add/add_expense_page.dart';
import 'package:fincy/features/balance/balance_gaps.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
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

const _receivedCopy =
    '₹480 more in Canara ••1234 than Fincy saw. Money received?';
const _window = 'Between 5 Dec, 3:10 pm and 6 Dec, 9:02 am';

final _add = find.text('Add it');
final _notNow = find.text('Not now');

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
  return engine;
}

void main() {
  group('Home notice', () {
    shellTest('shows the newest gap with Add it and Not now', (tester) async {
      await _open(tester, _credited);
      expect(find.text(_receivedCopy), findsOneWidget);
      expect(find.text(_window), findsOneWidget);
      expect(_add, findsOneWidget);
      expect(_notNow, findsOneWidget);
    });

    shellTest('no gap, no notice', (tester) async {
      await _open(tester, [_credit(10000, 10000, _first, '1234')]);
      expect(_add, findsNothing);
    });

    shellTest('Add it opens Add prefilled', (tester) async {
      await _open(tester, _credited);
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
        find.text(
          '₹ •••• more in Canara ••1234 than Fincy saw. Money received?',
        ),
        findsOneWidget,
      );
      expect(find.text(_receivedCopy), findsNothing);
      expect(_add, findsOneWidget);
    });

    shellTest('Not now hides it for good', (tester) async {
      final engine = await _open(tester, _credited);
      await tester.tap(_notNow);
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
      expect(
        find.text('₹500 less in Canara ••5678 than Fincy saw. Money spent?'),
        findsOneWidget,
      );
      expect(find.text(_receivedCopy), findsNothing);
      expect(_add, findsOneWidget);
      expect(find.textContaining('more'), findsNothing);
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
    shellTest(
      'lists the newest gap with Add it, Not now and Import statement',
      (tester) async {
        await _open(tester, [
          ..._credited,
          ..._spent,
        ], location: '/balance-checks');
        expect(find.text('Balance checks'), findsOneWidget);
        expect(find.text(_receivedCopy), findsNothing);
        expect(
          find.text('₹500 less in Canara ••5678 than Fincy saw. Money spent?'),
          findsOneWidget,
        );
        expect(_add, findsOneWidget);
        expect(_notNow, findsOneWidget);
        expect(find.text('Import statement'), findsOneWidget);
      },
    );

    shellTest('Not now removes one row; an empty page says so', (tester) async {
      await _open(tester, _credited, location: '/balance-checks');
      await tester.tap(_notNow);
      await settleReal(tester);
      expect(find.text('Nothing to check'), findsOneWidget);
    });

    shellTest('Add it opens Add prefilled with a spend', (tester) async {
      await _open(tester, _spent, location: '/balance-checks');
      await tester.tap(_add);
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
      expect(_add, findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
