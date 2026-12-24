import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_api.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

final _clock = DateTime.utc(2026, 12, 12, 6);

FakeApi _api({List<Object?> settlements = const []}) => splitsApi()
  ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()))
  ..on(
    'GET',
    '/v1/settlements',
    (_) => FakeReply(200, {'items': settlements, 'nextBefore': null}),
  );

Future<void> _open(WidgetTester tester, FakeApi api, String location) =>
    openSplits(
      tester,
      api,
      location: location,
      messages: sampleMessages,
      clock: () => _clock,
    );

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

FincyEngine _engine(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(Scaffold).first),
).read(engineProvider);

Future<List<LedgerEntry>> _ledger(WidgetTester tester) async {
  await _wait(tester);
  return (await tester.runAsync(() => _engine(tester).watchLedger().first))!;
}

Future<LedgerEntry> _chai(WidgetTester tester) async =>
    (await _ledger(tester)).firstWhere((e) => e.counterparty == 'CHAI POINT');

Future<void> _write(WidgetTester tester, Future<void> change) async {
  await tester.pumpAndSettle();
  var done = false;
  final result = change.whenComplete(() => done = true);
  for (var i = 0; i < 50 && !done; i++) {
    await _wait(tester);
  }
  await result;
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Opens the picker, ticks [ids] and uses them.
Future<void> _use(WidgetTester tester, List<int> ids) async {
  for (final id in ids) {
    await _tap(tester, find.byKey(ValueKey('settle-pay-$id')).first);
  }
  await settleTap(tester, 'settle-pick-use');
}

Future<void> _recordWith(WidgetTester tester, int id) async {
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-how-bank');
  await _use(tester, [id]);
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-record');
}

const _taken = FakeReply(409, {'error': 'client_id_reused'});

Map<String, Object?> _saved(LedgerEntry e) => {
  ...settlementJson(id: 'st9', paid: true, paise: e.paidAmount.value),
  'occurredOn': istDay(e.occurredAt).toIso8601String().substring(0, 10),
};

/// A [shellTest] that lets every engine write finish, passed or failed: one
/// still under way when the engine closes would hang the file for minutes.
void _test(String name, Future<void> Function(WidgetTester tester) body) =>
    shellTest(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await _drain(tester);
      }
    });

/// Writes are one at a time: once one more has run, the earlier ones have too.
/// Gives up instead of waiting for ever.
Future<void> _drain(WidgetTester tester) async {
  if (find.byType(Scaffold).evaluate().isEmpty) return;
  var done = false;
  unawaited(_engine(tester).reclassify().whenComplete(() => done = true));
  for (var i = 0; i < 50 && !done; i++) {
    await _wait(tester);
  }
}

void main() {
  _test('a payment in two settle-ups has a row for each, and each opens '
      'its own', (tester) async {
    final api = _api()
      ..on(
        'GET',
        '/v1/settlements/st2',
        (_) => FakeReply(200, settlementJson(id: 'st2', paise: 7000)),
      );
    await _open(tester, api, '/');
    final chai = await _chai(tester);
    for (final (id, paise) in const [('st1', 5000), ('st2', 7000)]) {
      await _write(
        tester,
        _engine(tester).setSettlementLinks(id, {chai.id: Paise(paise)}),
      );
    }
    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).go('/txn/${chai.id}');
    await tester.pumpAndSettle();
    expect(find.text('Settle-up ₹50'), findsOneWidget);
    await _tap(tester, find.text('Settle-up ₹70'));
    await _wait(tester);
    await tester.pumpAndSettle();
    expect(api.count('GET', '/v1/settlements/st2'), 1);
    expect(api.count('GET', '/v1/settlements/st1'), 0);
  });

  group('a retry the server says it already has', () {
    _test('links the payments to the saved settle-up', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      final chai = await _chai(tester);
      api
        ..on(
          'POST',
          '/v1/settlements',
          (_) => const FakeReply(409, {
            'error': 'client_id_reused',
            'settlementId': 'st9',
          }),
        )
        ..on('GET', '/v1/settlements/st9', (_) => FakeReply(200, _saved(chai)));
      await _recordWith(tester, chai.id);
      expect((await _chai(tester)).settlementLinks, {'st9': chai.paidAmount});
      expect(
        find.text('Your earlier try was saved. These changes were not.'),
        findsOneWidget,
      );
    });

    _test('says so when the saved one cannot be found', (tester) async {
      final api = _api();
      await _open(tester, api, '/settle/$priyaId');
      final chai = await _chai(tester);
      api.on('POST', '/v1/settlements', (_) => _taken);
      await _recordWith(tester, chai.id);
      expect((await _chai(tester)).settlementLinks, isEmpty);
      expect(
        find.textContaining('the payments were not linked'),
        findsOneWidget,
      );
    });
  });

  _test('a settle-up with no payment can have one linked', (tester) async {
    final api = _api(settlements: [settlementJson(paid: true, paise: 35000)]);
    await _open(tester, api, '/person/$priyaId');
    final chai = await _chai(tester);
    await _tap(tester, find.textContaining('Settled ₹350'));
    await _tap(tester, find.text('Link a payment'));
    await _use(tester, [chai.id]);
    expect((await _chai(tester)).settlementLinks, {'st1': chai.paidAmount});
    await tester.pumpAndSettle();
    expect(find.text('Change payments'), findsOneWidget);
  });

  _test('a long note is cut as the server counts it, the cash line kept', (
    tester,
  ) async {
    final api = _api();
    await _open(tester, api, '/settle/$rohanId');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-cash');
    await settleTap(tester, 'settle-next');
    await tester.enterText(
      find.byKey(const ValueKey('settle-note-field')),
      '😀' * 150,
    );
    await tester.pump();
    await settleTap(tester, 'settle-record');
    final body = api.requests.lastWhere((r) => r.method == 'POST').body! as Map;
    final note = body['note']! as String;
    expect(note.length, lessThanOrEqualTo(200));
    expect(note, endsWith('😀 · Cash ₹1,240'));
    expect(note, note.characters.toString());
    expect(note.runes.where((r) => r >= 0xD800 && r <= 0xDFFF), isEmpty);
  });

  _test('a payment trimmed away does not set the date', (tester) async {
    final api = _api();
    await _open(tester, api, '/settle/$priyaId');
    final debits = [
      for (final e in await _ledger(tester))
        if (e.direction == Direction.debit) e,
    ]..sort((a, b) => a.occurredAt.compareTo(b.occurredAt));
    final first = debits.firstWhere((e) => e.paidAmount.value >= 35000);
    final later = debits.last;
    expect(later.occurredAt.isAfter(first.occurredAt), isTrue);
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-bank');
    await _use(tester, [first.id]);
    await _tap(tester, find.text('Add payment'));
    await _use(tester, [later.id]);
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-over-trim');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-record');
    final body = api.requests.lastWhere((r) => r.method == 'POST').body! as Map;
    expect(
      body['occurredOn'],
      istDay(first.occurredAt).toIso8601String().substring(0, 10),
    );
  });

  _test('a part a corrected amount left at ₹0 shows nowhere and is never '
      'sent back', (tester) async {
    final api = _api(settlements: [settlementJson(paid: true, paise: 35000)]);
    await _open(tester, api, '/person/$priyaId');
    final chai = await _chai(tester);
    final engine = _engine(tester);
    for (final (id, paise) in const [('st2', 5000), ('st1', 7000)]) {
      await _write(
        tester,
        engine.setSettlementLinks(id, {chai.id: Paise(paise)}),
      );
    }
    // The amount is corrected down: st2 takes it all, st1 is left with ₹0.
    await _write(
      tester,
      engine.database
          .customStatement(
            'update transactions set amount_paise = 5000 where id = ${chai.id}',
          )
          .then((_) => engine.reclassify()),
    );
    expect((await _chai(tester)).settlementLinks['st1'], const Paise(0));

    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).go('/txn/${chai.id}');
    await tester.pumpAndSettle();
    expect(find.text('Settle-up ₹50'), findsOneWidget);
    expect(find.text('Settle-up ₹0'), findsNothing);
    GoRouter.of(
      tester.element(find.byType(Scaffold).first),
    ).go('/person/$priyaId');
    await tester.pumpAndSettle();
    await _tap(tester, find.textContaining('Settled ₹350'));
    expect(
      find.byKey(ValueKey('settle-linked-payment-${chai.id}')),
      findsNothing,
    );
    final other = (await _ledger(
      tester,
    )).firstWhere((e) => e.direction == Direction.debit && e.id != chai.id);
    await _tap(tester, find.text('Link a payment'));
    await _use(tester, [other.id]);
    await _wait(tester);
    final links = (await _ledger(
      tester,
    )).firstWhere((e) => e.id == other.id).settlementLinks;
    expect(links['st1']!.value, greaterThan(0));
  });
}
