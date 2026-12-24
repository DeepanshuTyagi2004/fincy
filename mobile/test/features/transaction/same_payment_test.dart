import 'dart:async';

import 'package:fincy/features/transaction/same_payment_sheet.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/entries.dart';
import '../../support/fake_host_api.dart';
import '../../support/pump_fincy.dart' show smallPhone;
import '../../support/shell_harness.dart';

/// Lets the real database answer while the screen keeps pumping: a loading
/// state animates, so `pumpAndSettle` would never end.
Future<void> _load(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

IncomingSms _sms(int day, {String payee = 'BARBEQUE NATION'}) => IncomingSms(
  sender: 'AD-HDFCBK',
  body: RawText(
    'Rs 450.00 debited from A/c XX1234 to $payee. UPI '
    'Reference number 63451111111$day',
  ),
  receivedAt: DateTime.utc(2026, 12, day, 6),
);

/// Two ₹450 payments, on 8 and 7 Dec: their ids.
Future<(FincyEngine, int, int)> _pair(
  WidgetTester tester, {
  String payee = 'BARBEQUE NATION',
}) async {
  final engine = await openEngine(
    tester,
    messages: [
      _sms(8, payee: payee),
      _sms(7, payee: payee),
    ],
  );
  final all = (await tester.runAsync(() => engine.watchLedger().first))!;
  return (engine, all.first.id, all.last.id);
}

Future<List<LedgerEntry>> _ledger(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLedger().first))!;

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _load(tester);
}

Future<void> _more(WidgetTester tester, String action) async {
  await _tap(tester, find.byKey(const ValueKey('txn-more')));
  await _tap(tester, find.text(action));
}

Future<void> _open(
  WidgetTester tester,
  FincyEngine engine,
  int id, {
  FakeHostApi? host,
}) async {
  await pumpApp(
    tester,
    engine,
    initialLocation: '/txn/$id',
    host: host,
    settle: false,
  );
  await _load(tester);
}

/// Makes the database refuse [event] on the user's decisions, so the engine
/// call really fails.
Future<void> _refuse(
  WidgetTester tester,
  FincyEngine engine,
  String event,
) async => tester.runAsync(
  () => engine.database.customStatement(
    'CREATE TRIGGER refuse BEFORE $event ON user_decisions '
    "BEGIN SELECT RAISE(ABORT, 'no'); END",
  ),
);

class _CancelFails extends FakeHostApi {
  @override
  Future<void> cancelPaymentAlerts(List<int> txnIds) async =>
      throw StateError('cancel');
}

/// Leaves the payment's page for Home.
Future<void> _leave(WidgetTester tester) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/home');
  await _load(tester);
}

const _same = 'Same as another payment';
const _notSame = 'Not the same payment';

final _field = find.byKey(const ValueKey('list-search'));
final _none = find.byKey(const ValueKey('list-search-none'));

void main() {
  shellTest('linking counts once, and Undo counts both again', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    final host = FakeHostApi();
    await _open(tester, engine, opened, host: host);
    await _more(tester, _same);
    expect(find.text('Which one is the same payment?'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Open payment BARBEQUE NATION, 7 Dec 2026')),
      findsOneWidget,
    );
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));

    expect(find.text('Linked. Counted once.'), findsOneWidget);
    expect((await _ledger(tester, engine)).single.id, opened);
    expect(host.alertCalls, contains('cancel:$other'));

    await _tap(tester, find.text('Undo'));
    expect(await _ledger(tester, engine), hasLength(2));
  });

  shellTest('money received has Link among its round buttons', (tester) async {
    final (engine, _, _) = await _pair(tester);
    final id = (await tester.runAsync(
      () => engine.addManualIncome(
        amount: const Paise(50000),
        occurredAt: DateTime.utc(2026, 12, 7, 6),
        label: 'Asha',
      ),
    ))!;
    await _open(tester, engine, id);
    await _tap(tester, find.byKey(const ValueKey('txn-same')));
    expect(find.text('Which one is the same payment?'), findsOneWidget);
  });

  shellTest('Not the same payment brings back every copy', (tester) async {
    final engine = await openEngine(
      tester,
      messages: [_sms(8), _sms(7), _sms(6)],
    );
    final ids = [for (final e in await _ledger(tester, engine)) e.id];
    // A chain: the third is a copy of the second, itself a copy of the first.
    await tester.runAsync(() async {
      await engine.linkSamePayment(ids[1], ids[2]);
      await engine.linkSamePayment(ids[0], ids[1]);
    });
    await _open(tester, engine, ids[0]);
    await _more(tester, _notSame);

    expect(find.text('They are separate payments again.'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(3));
  });

  shellTest('Not the same payment is all or nothing', (tester) async {
    final engine = await openEngine(
      tester,
      messages: [_sms(8), _sms(7), _sms(6)],
    );
    final ids = [for (final e in await _ledger(tester, engine)) e.id];
    await tester.runAsync(() async {
      await engine.linkSamePayment(ids[0], ids[1]);
      await engine.linkSamePayment(ids[0], ids[2]);
      await engine.database.customStatement(
        'CREATE TRIGGER refuse BEFORE DELETE ON user_decisions '
        "WHEN OLD.txn_id = ${ids[2]} BEGIN SELECT RAISE(ABORT, 'no'); END",
      );
    });
    await _open(tester, engine, ids[0]);
    await _more(tester, _notSame);

    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(1));
  });

  shellTest('Undo works after leaving the page', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));
    await _leave(tester);

    await _tap(tester, find.text('Undo'));

    expect(await _ledger(tester, engine), hasLength(2));
    expect(tester.takeException(), isNull);
  });

  shellTest('Undo tapped twice runs once', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));

    await tester.tap(find.text('Undo'));
    await tester.tap(find.text('Undo'));
    await _load(tester);

    expect(find.text('Could not save that. Try again.'), findsNothing);
    expect(await _ledger(tester, engine), hasLength(2));
  });

  shellTest("the copy's alert goes when the page closed while linking", (
    tester,
  ) async {
    final (engine, opened, other) = await _pair(tester);
    final host = FakeHostApi();
    await _open(tester, engine, opened, host: host);
    await _more(tester, _same);
    // Holds the database, so the link is still waiting when the page closes.
    final gate = Completer<void>();
    late final Future<void> held;
    await tester.runAsync(() async {
      held = engine.database.transaction(() => gate.future);
    });
    await tester.tap(find.byKey(ValueKey('same-pick-$other')));
    await _leave(tester);
    expect(host.alertCalls, isNot(contains('cancel:$other')));

    await tester.runAsync(() async {
      gate.complete();
      await held;
    });
    await _load(tester);

    expect(await _ledger(tester, engine), hasLength(1));
    expect(host.alertCalls, contains('cancel:$other'));
  });

  shellTest('the list is not kept once the sheet closes', (tester) async {
    final (engine, opened, _) = await _pair(tester);
    await _open(tester, engine, opened);
    await _more(tester, _same);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(container.exists(samePaymentCandidatesProvider(opened)), isTrue);

    await tester.tapAt(const Offset(10, 10));
    await _load(tester);

    expect(container.exists(samePaymentCandidatesProvider(opened)), isFalse);
  });

  shellTest("a copy's page shows the kept payment and acts on it", (
    tester,
  ) async {
    final (engine, kept, copy) = await _pair(tester);
    await tester.runAsync(() => engine.linkSamePayment(kept, copy));
    await _open(tester, engine, copy);

    expect(find.text('BARBEQUE NATION'), findsWidgets);
    expect(find.text('8 Dec 2026, 11:30 am'), findsOneWidget);
    await _more(tester, 'Mark as self-transfer');
    expect(
      (await _ledger(tester, engine)).single.ledgerClass,
      LedgerClass.transfer,
    );
  });

  shellTest('the page stays when the picked payment is the one kept', (
    tester,
  ) async {
    final (engine, opened, other) = await _pair(tester);
    // A split is never given up: the other payment is kept.
    await tester.runAsync(
      () => engine.setSplitShare(
        other,
        splitId: 's1',
        myShare: const Paise(20000),
        splitAmount: const Paise(45000),
      ),
    );
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));

    expect(find.text('Payment not found'), findsNothing);
    expect(find.text('7 Dec 2026, 11:30 am'), findsOneWidget);
    expect(find.byKey(const ValueKey('txn-your-share')), findsOneWidget);
  });

  shellTest('a row of the picker opens that payment', (tester) async {
    final (engine, opened, _) = await _pair(tester);
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(
      tester,
      find.bySemanticsLabel(RegExp('Open payment BARBEQUE NATION, 7 Dec')),
    );
    expect(find.text('7 Dec 2026, 11:30 am'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(2));
  });

  shellTest('two payments that are both split are not linked', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    await tester.runAsync(() async {
      for (final id in [opened, other]) {
        await engine.setSplitShare(
          id,
          splitId: 's$id',
          myShare: const Paise(20000),
          splitAmount: const Paise(45000),
        );
      }
    });
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));

    expect(
      find.text(
        'Both have a split, settle-up or linked group. Remove one first.',
      ),
      findsOneWidget,
    );
    expect(await _ledger(tester, engine), hasLength(2));
  });

  shellTest('a link or Undo that cannot be saved says so', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    await _refuse(tester, engine, 'INSERT');
    await _open(tester, engine, opened);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(2));

    await tester.runAsync(
      () => engine.database.customStatement('DROP TRIGGER refuse'),
    );
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));
    await _refuse(tester, engine, 'DELETE');
    await _tap(tester, find.text('Undo'));
    expect(find.text('Could not save that. Try again.'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(1));

    await _more(tester, _notSame);
    expect(find.text('They are separate payments again.'), findsNothing);
    expect(await _ledger(tester, engine), hasLength(1));
  });

  shellTest('an alert that cannot be dropped does not undo the link', (
    tester,
  ) async {
    final (engine, opened, other) = await _pair(tester);
    await _open(tester, engine, opened, host: _CancelFails());
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-$other')));
    expect(find.text('Linked. Counted once.'), findsOneWidget);
    expect(await _ledger(tester, engine), hasLength(1));
  });

  shellTest('with no other payment of the amount the sheet says so', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: [_sms(8)]);
    final id = (await _ledger(tester, engine)).single.id;
    await _open(tester, engine, id);
    await _more(tester, _same);
    expect(
      find.text('No other payment of this amount within 7 days.'),
      findsOneWidget,
    );
  });

  shellTest('a list that cannot be read offers a retry', (tester) async {
    final (engine, opened, other) = await _pair(tester);
    var fail = true;
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/$opened',
      settle: false,
      overrides: [
        samePaymentCandidatesProvider.overrideWith((ref, id) async {
          if (fail) throw StateError('read');
          return engine.samePaymentCandidates(id);
        }),
      ],
    );
    await _load(tester);
    await _more(tester, _same);
    fail = false;
    await _tap(tester, find.text('Try again'));
    expect(find.byKey(ValueKey('same-pick-$other')), findsOneWidget);
  });

  shellTest('a cash part cannot be marked as the same payment', (tester) async {
    final (engine, paid, _) = await _pair(tester);
    await tester.runAsync(
      () => engine.setSplitShare(
        paid,
        splitId: 's1',
        myShare: const Paise(60000),
        splitAmount: const Paise(80000),
      ),
    );
    final cash = (await _ledger(
      tester,
      engine,
    )).singleWhere((e) => e.cashPartOf == paid).id;
    await _open(tester, engine, cash);
    await _tap(tester, find.byKey(const ValueKey('txn-more')));
    expect(find.text(_same), findsNothing);
    expect(find.text(_notSame), findsNothing);
  });

  shellTest('the original SMS of the copy shows on the kept payment', (
    tester,
  ) async {
    final engine = await openEngine(tester, messages: [_sms(7)]);
    await tester.runAsync(
      () => engine.ingestEmails([
        IncomingEmail(
          messageId: 'm1',
          from: 'alerts@hdfcbank.bank.in',
          subject: RawText('You have done a UPI txn. Check details!'),
          body: RawText(
            'Rs.450.00 is debited from your account ending 1234 towards VPA '
            'user@ibl (NAME) on 01-12-26.',
          ),
          receivedAt: DateTime.utc(2026, 12, 2, 6),
        ),
      ]),
    );
    final all = await _ledger(tester, engine);
    expect(all, hasLength(2));
    final email = all.singleWhere((e) => e.channels.contains(Channel.email));
    final sms = all.singleWhere((e) => e.channels.contains(Channel.sms));
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/${email.id}',
      platform: TargetPlatform.android,
      settle: false,
    );
    await _load(tester);
    final view = find.byKey(const ValueKey('txn-view-sms'));
    expect(view, findsNothing);
    await _more(tester, _same);
    await _tap(tester, find.byKey(ValueKey('same-pick-${sms.id}')));
    expect(view, findsOneWidget);
  });

  shellTest('the empty list fits a small phone at large text', (tester) async {
    final engine = await openEngine(tester, messages: [_sms(8)]);
    final id = (await _ledger(tester, engine)).single.id;
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/$id',
      textScale: 2,
      size: smallPhone,
      settle: false,
    );
    await _load(tester);
    await _more(tester, _same);
    expect(
      find.text('No other payment of this amount within 7 days.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  shellTest('the failed list fits a small phone at large text', (tester) async {
    final (engine, opened, _) = await _pair(tester);
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/$opened',
      textScale: 2,
      size: smallPhone,
      settle: false,
      overrides: [
        samePaymentCandidatesProvider.overrideWith(
          (ref, id) async => throw StateError('read'),
        ),
      ],
    );
    await _load(tester);
    await _more(tester, _same);
    await tester.ensureVisible(find.text('Try again'));
    expect(tester.takeException(), isNull);
  });

  shellTest('the picker fits a small phone at large text', (tester) async {
    final (engine, opened, other) = await _pair(
      tester,
      payee: 'SRI VENKATESHWARA SUPER SPECIALITY HOSPITAL AND RESEARCH CENTRE',
    );
    await pumpApp(
      tester,
      engine,
      initialLocation: '/txn/$opened',
      textScale: 2,
      size: smallPhone,
      settle: false,
    );
    await _load(tester);
    await _more(tester, _same);
    final pick = find.byKey(ValueKey('same-pick-$other'));
    expect(pick, findsOneWidget);
    expect(tester.getSize(pick).shortestSide, greaterThanOrEqualTo(48));
    expect(tester.takeException(), isNull);
  });

  for (final (linked, message) in [
    (false, 'This entry, from every screen and total'),
    (
      true,
      'This entry and the copies linked to it, from every screen and total',
    ),
  ]) {
    shellTest('deleting an entry with copies: $linked says so', (tester) async {
      final engine = await openEngine(tester);
      Future<int> add() async => (await tester.runAsync(
        () => engine.addManualExpense(
          amount: const Paise(45000),
          occurredAt: DateTime.utc(2026, 12, 8, 6),
          label: 'tea',
        ),
      ))!;
      final entry = await add();
      final other = await add();
      if (linked) {
        await tester.runAsync(() => engine.linkSamePayment(entry, other));
      }
      await _open(tester, engine, entry);
      await _more(tester, 'Delete entry');

      expect(find.text(message), findsOneWidget);
    });
  }

  for (final count in [7, 8]) {
    shellTest('$count candidates: a search field from 8 on', (tester) async {
      final (engine, a, _) = await _pair(tester);
      await pumpApp(
        tester,
        engine,
        initialLocation: '/txn/$a',
        settle: false,
        size: const Size(390, 2000),
        overrides: [
          samePaymentCandidatesProvider(a).overrideWith(
            (ref) async => [
              for (var i = 1; i <= count; i++)
                entry(id: 100 + i, counterparty: 'Shop$i'),
            ],
          ),
        ],
      );
      await _load(tester);
      await _more(tester, _same);
      if (count < 8) {
        expect(_field, findsNothing);
        return;
      }
      await tester.enterText(_field, 'shop3 486');
      await _load(tester);
      expect(find.byKey(const ValueKey('same-pick-103')), findsOneWidget);
      expect(find.byKey(const ValueKey('same-pick-104')), findsNothing);
      await tester.enterText(_field, 'zzzz');
      await _load(tester);
      expect(_none, findsOneWidget);
    });
  }
}
