import 'dart:async';

import 'package:fincy/app/format.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/settlement_detail_sheet.dart';
import 'package:fincy/features/splits/settlement_link.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/fincy_check.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

Finder _key(String key) => find.byKey(ValueKey(key));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

FincyEngine _engine(WidgetTester tester) =>
    _container(tester).read(engineProvider);

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Lets an engine write finish: it needs frames between real waits, so it is
/// never awaited inside `runAsync`. Bounded, so a test cannot hang on it.
Future<void> _write(WidgetTester tester, Future<void> write) async {
  var done = false;
  unawaited(write.whenComplete(() => done = true));
  for (var i = 0; i < 50 && !done; i++) {
    await _wait(tester);
  }
  expect(done, isTrue, reason: 'the engine write did not finish');
}

/// A [shellTest] whose engine writes finish before the engine closes, even
/// when it fails: an open one would hang the close.
void _engineTest(String name, Future<void> Function(WidgetTester) body) =>
    shellTest(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await _write(tester, _engine(tester).reclassify());
      }
    });

Future<LedgerEntry> _chai(WidgetTester tester) async {
  await _wait(tester);
  final all = await tester.runAsync(() => _engine(tester).watchLedger().first);
  return all!.firstWhere((e) => e.counterparty == 'CHAI POINT');
}

FakeApi _api({int net = -35000, List<FakeReply>? replies}) {
  final api = splitsApi(balances: [balance(rohanId, 'Rohan Mehta', net)])
    ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));
  if (replies != null) api.reply('POST', '/v1/settlements', replies);
  return api;
}

Future<void> _open(WidgetTester tester, FakeApi api) => openSplits(
  tester,
  api,
  location: '/settle/$rohanId',
  messages: sampleMessages,
  clock: () => DateTime.utc(2026, 12, 12, 6),
);

List<Map<String, Object?>> _posts(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/settlements')
      r.body! as Map<String, Object?>,
];

/// The server now says Rohan's balance is [net]; null: the groups cancel out.
Future<void> _push(WidgetTester tester, FakeApi api, int? net) async {
  final row = {
    ...balance(rohanId, 'Rohan Mehta', net ?? 0),
    'parts': <Object?>[],
  };
  api
    ..on('GET', '/v1/balances', (_) => FakeReply(200, net == null ? [] : [row]))
    ..on(
      'GET',
      '/v1/balances/breakdown',
      (_) => FakeReply(200, net == null ? [row] : []),
    );
  invalidateSplitsData(_container(tester).invalidate);
  await tester.pumpAndSettle();
}

/// Amount step to the parts step: ₹[cash] in cash.
Future<void> _toParts(WidgetTester tester, String cash) async {
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-how-cash');
  await settleTap(tester, 'settle-part-amount-0');
  await settleType(tester, cash);
  await settleTap(tester, 'settle-part-save');
}

/// What is on the confirm step.
String _button(WidgetTester tester) =>
    tester.widget<FincyButton>(_key('settle-record')).label;

String _rupees(int paise) => formatRupees(Paise(paise));

/// Goes on from wherever the form is and records; checks that what is sent is
/// what the button says, in the direction the text says, on the day shown.
Future<void> _finish(WidgetTester tester, FakeApi api) async {
  final before = _posts(api).length;
  String sentence(bool paid, int paise) =>
      '${paid ? 'You paid Rohan' : 'Rohan paid you'} ${_rupees(paise)}';
  for (var i = 0; i < 6; i++) {
    if (_key('settle-record').evaluate().isNotEmpty) {
      final paid = find.textContaining('You paid Rohan ').evaluate().isNotEmpty;
      final paise = [
        for (final p in [20000, 35000, 50000])
          if (_button(tester).endsWith(' ${_rupees(p)}')) p,
      ].single;
      expect(find.text(sentence(paid, paise)), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      await settleTap(tester, 'settle-record');
      _expectSent(api, before, paid: paid, paise: paise);
      return;
    }
    if (_key('settle-over-trim').evaluate().isNotEmpty) {
      await settleTap(tester, 'settle-over-trim');
      await settleTap(tester, 'settle-next');
    } else if (_key('settle-how-cash').evaluate().isNotEmpty) {
      await settleTap(tester, 'settle-how-cash');
    } else if (find.text('Mark as settled').evaluate().isNotEmpty) {
      await settleTap(tester, 'settle-next');
      _expectSent(api, before, paid: false, paise: 0);
      return;
    } else {
      // The amount step or the parts.
      final paid = find.text('You paid Rohan').evaluate().isNotEmpty;
      final quick = _key('settle-quick').evaluate().isNotEmpty;
      if (quick) {
        final paise = int.parse(
          settleAmount(tester).replaceAll(RegExp('[^0-9]'), ''),
        );
        await settleTap(tester, 'settle-quick');
        _expectSent(api, before, paid: paid, paise: paise * 100);
        return;
      }
      // With nothing owed any more the pad starts empty.
      if (_key('amount-total').evaluate().isNotEmpty &&
          !settleAmount(tester).contains(RegExp('[1-9]'))) {
        await settleType(tester, '350');
        continue;
      }
      await settleTap(tester, 'settle-next');
    }
  }
  fail('never reached a record button');
}

void _expectSent(
  FakeApi api,
  int before, {
  required bool paid,
  required int paise,
}) {
  final posts = _posts(api);
  expect(posts, hasLength(before + 1));
  expect(posts.last['direction'], paid ? 'paid' : 'received');
  expect(posts.last['paise'], paise);
  if (paise > 0) expect(posts.last['occurredOn'], '2026-12-12');
}

void main() {
  group('the settle page, step by balance by send', () {
    const balances = <String, int?>{
      'grows': -50000,
      'shrinks': -20000,
      'goes to 0': 0,
      'turns': 35000,
      'cancels out': null,
    };
    const sends = ['nothing sent', 'no reply', 'refused'];
    for (final step in ['amount', 'parts', 'extra', 'confirm', 'exact']) {
      for (final MapEntry(key: change, value: net) in balances.entries) {
        for (final send in sends) {
          shellTest('$step, the balance $change, $send', (tester) async {
            final api = _api(
              replies: send == 'nothing sent'
                  ? null
                  : [
                      FakeReply(send == 'refused' ? 400 : 500, const {}),
                      FakeReply(201, settlementJson()),
                    ],
            );
            await _open(tester, api);
            // 'exact' is the confirm step with no extra.
            final over = step != 'exact' && step != 'amount';
            if (step != 'amount') {
              await _toParts(tester, over ? '500' : '350');
              if (step != 'parts') await settleTap(tester, 'settle-next');
              if (step == 'extra' || step == 'confirm') {
                await settleTap(tester, 'settle-over-trim');
              }
              if (step == 'confirm') await settleTap(tester, 'settle-next');
            }
            if (send != 'nothing sent') {
              if (step == 'amount') {
                await settleTap(tester, 'settle-quick');
              } else {
                // Send from the confirm step, then go back to [step].
                if (step == 'parts') await settleTap(tester, 'settle-next');
                if (step == 'parts' || step == 'extra') {
                  if (step == 'parts') {
                    await settleTap(tester, 'settle-over-trim');
                  }
                  await settleTap(tester, 'settle-next');
                }
                await settleTap(tester, 'settle-record');
                if (step == 'parts') {
                  await settleTap(tester, 'splits-back');
                  await settleTap(tester, 'splits-back');
                }
                if (step == 'extra') await settleTap(tester, 'splits-back');
              }
            }
            final confirming = _key('settle-record').evaluate().isNotEmpty;
            final shown = confirming ? _button(tester) : null;
            await _push(tester, api, net);
            // On confirm the amount never changes by itself.
            if (confirming && _key('settle-record').evaluate().isNotEmpty) {
              expect(_button(tester), shown);
            }
            // What was entered keeps its direction; an untouched amount step
            // follows the balance.
            await _finish(tester, api);
            final entered = step != 'amount' || send == 'no reply';
            if (net != null && net != 0 || entered) {
              expect(
                _posts(api).last['direction'],
                entered || net! < 0 ? 'paid' : 'received',
              );
            }
          });
        }
      }
    }
  });

  group('2: what was cut stays cut', () {
    shellTest('"something else" keeps its reason when the balance moves', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await _toParts(tester, '500');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-over-other');
      await tester.enterText(_key('settle-why'), 'dinner');
      await tester.pump();
      await settleTap(tester, 'settle-next');
      await _push(tester, api, 0);
      expect(_button(tester), 'Record ₹350');
      await settleTap(tester, 'settle-record');
      expect(_posts(api).single['paise'], 35000);
      expect(_posts(api).single['note'], contains('₹150'));
      expect(_posts(api).single['note'], contains('dinner'));
    });

    shellTest('the line about the money left out stays', (tester) async {
      final api = _api();
      await _open(tester, api);
      await _toParts(tester, '500');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-over-trim');
      await settleTap(tester, 'settle-next');
      final line = find.textContaining('₹150');
      expect(line, findsOneWidget);
      await _push(tester, api, 35000);
      expect(_button(tester), 'Record ₹350');
      expect(line, findsOneWidget);
    });
  });

  group('3: the day of a record with no reply', () {
    _engineTest('does not hold a payment chosen afterwards', (tester) async {
      final api = _api(
        replies: [const FakeReply(500, {}), FakeReply(201, settlementJson())],
      );
      await _open(tester, api);
      final chai = await _chai(tester);
      await settleTap(tester, 'settle-quick');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      await _tap(tester, _key('settle-pay-${chai.id}').first);
      await settleTap(tester, 'settle-pick-use');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-record');
      expect(_posts(api).last['occurredOn'], '2026-12-07');
    });

    shellTest('gives way to a day picked afterwards', (tester) async {
      final api = _api(
        replies: [const FakeReply(500, {}), FakeReply(201, settlementJson())],
      );
      await _open(tester, api);
      await _toParts(tester, '350');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-record');
      await settleTap(tester, 'settle-when');
      await settleTap(tester, 'date-day-9');
      await settleTap(tester, 'date-done');
      await settleTap(tester, 'settle-record');
      expect(_posts(api).last['occurredOn'], '2026-12-09');
    });
  });

  group('1 and 4: a payment already in keeps its amount', () {
    /// A ₹120 settle-up with ₹50 of CHAI POINT linked (₹70 was cash), with
    /// "change payments" open.
    Future<LedgerEntry> change(WidgetTester tester) async {
      await openSplits(
        tester,
        splitsApi(),
        messages: sampleMessages,
        clock: () => DateTime.utc(2026, 12, 12, 6),
      );
      final chai = await _chai(tester);
      await _write(
        tester,
        _engine(tester).setSettlementLinks('st1', {chai.id: const Paise(5000)}),
      );
      unawaited(
        showSettlementDetail(
          tester.element(find.byType(Scaffold).first),
          Settlement.fromJson(settlementJson(paise: 12000, paid: true)),
          (_) => 'Rohan Mehta',
        ),
      );
      await tester.pumpAndSettle();
      await _wait(tester);
      await _tap(tester, _key('settle-detail-link'));
      return chai;
    }

    Future<int> linked(WidgetTester tester) async {
      await settleTap(tester, 'settle-pick-use');
      await _wait(tester);
      final parts = await tester.runAsync(
        () => linkedPayments(_engine(tester), 'st1'),
      );
      return parts!.single.part.value;
    }

    Finder chosen(int paise) => find.text('${_rupees(paise)} chosen');

    _engineTest('changing nothing links nothing more', (tester) async {
      await change(tester);
      expect(chosen(5000), findsOneWidget);
      expect(find.text('₹70 is not covered by a payment.'), findsOneWidget);
      expect(await linked(tester), 5000);
    });

    _engineTest('ticking it again takes all it can', (tester) async {
      final chai = await change(tester);
      final check = find.descendant(
        of: _key('settle-pay-${chai.id}').first,
        matching: find.byType(FincyCheck),
      );
      await _tap(tester, check);
      await _tap(tester, check);
      expect(chosen(12000), findsOneWidget);
      expect(await linked(tester), 12000);
    });

    _engineTest('an amount the user lowered does not grow back', (
      tester,
    ) async {
      final api = _api(net: -12000);
      await _open(tester, api);
      final chai = await _chai(tester);
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-bank');
      await _tap(tester, _key('settle-pay-${chai.id}').first);
      await settleTap(tester, 'settle-pick-use');
      await settleTap(tester, 'settle-part-amount-0');
      await settleType(tester, '50');
      await settleTap(tester, 'settle-part-save');
      await _tap(tester, find.text('Add payment'));
      expect(chosen(5000), findsOneWidget);
      await settleTap(tester, 'settle-pick-use');
      expect(find.text('₹50 in 1 part'), findsOneWidget);
    });
  });
}
