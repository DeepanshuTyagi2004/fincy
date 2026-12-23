import 'dart:async';

import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/settlement_detail_sheet.dart';
import 'package:fincy/features/splits/settlement_link.dart';
import 'package:fincy/features/splits/split_form_popup.dart';
import 'package:fincy/features/splits/split_math.dart';
import 'package:fincy/features/splits/split_plan.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/split_pad.dart';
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

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

FincyEngine _engine(WidgetTester tester) =>
    _container(tester).read(engineProvider);

/// The sample payment to CHAI POINT, ₹120.
Future<LedgerEntry> _chai(WidgetTester tester) async {
  await _wait(tester);
  final all = await tester.runAsync(() => _engine(tester).watchLedger().first);
  return all!.firstWhere((e) => e.counterparty == 'CHAI POINT');
}

/// Every engine write finishes before the engine closes.
Future<void> _drain(WidgetTester tester) async {
  var done = false;
  unawaited(_engine(tester).reclassify().whenComplete(() => done = true));
  for (var i = 0; i < 50 && !done; i++) {
    await _wait(tester);
  }
}

FakeApi _api({List<Object?>? balances}) =>
    splitsApi(balances: balances)
      ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));

Future<void> _open(WidgetTester tester, FakeApi api, {String id = rohanId}) =>
    openSplits(
      tester,
      api,
      location: '/settle/$id',
      messages: sampleMessages,
      clock: () => DateTime.utc(2026, 12, 12, 6),
    );

List<Map<String, Object?>> _posts(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/settlements')
      r.body! as Map<String, Object?>,
];

/// The server now says Rohan's balance is [net]; [cancels] out when it is
/// only the groups that net to nothing.
Future<void> _push(
  WidgetTester tester,
  FakeApi api,
  int net, {
  bool cancels = false,
}) async {
  final row = {...balance(rohanId, 'Rohan Mehta', net), 'parts': <Object?>[]};
  api
    ..on('GET', '/v1/balances', (_) => FakeReply(200, cancels ? [] : [row]))
    ..on(
      'GET',
      '/v1/balances/breakdown',
      (_) => FakeReply(200, cancels ? [row] : []),
    );
  invalidateSplitsData(_container(tester).invalidate);
  await tester.pumpAndSettle();
}

/// Amount step to the confirm step, all in cash; [type] when nothing is owed.
Future<void> _toConfirm(WidgetTester tester, {String? type}) async {
  if (type != null) await settleType(tester, type);
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-how-cash');
  await settleTap(tester, 'settle-next');
}

void main() {
  group('1: the balance moves while settling up', () {
    for (final (name, from, to, cancels) in const [
      ('they owe, then nothing', 124000, 0, false),
      ('I owe, then nothing', -35000, 0, false),
      ('nothing, then I owe', 0, -35000, false),
      ('nothing, then they owe', 0, 35000, false),
      ('they owe, then I owe', 124000, -35000, false),
      ('I owe, then they owe', -35000, 124000, false),
      ('I owe, then it cancels out', -35000, 0, true),
    ]) {
      shellTest('$name: the direction entered stays', (tester) async {
        final api = _api(balances: [balance(rohanId, 'Rohan Mehta', from)]);
        await _open(tester, api);
        await _toConfirm(tester, type: from == 0 ? '120' : null);
        final paid = from < 0;
        final paise = from == 0 ? 12000 : from.abs();
        final title =
            '${paid ? 'You paid Rohan' : 'Rohan paid you'} '
            '₹${paise ~/ 100 >= 1000 ? '1,240' : paise ~/ 100}';
        expect(find.text(title), findsOneWidget);
        await _push(tester, api, to, cancels: cancels);
        expect(find.textContaining('The balance changed'), findsOneWidget);
        expect(find.text(title), findsOneWidget);
        await settleTap(tester, 'settle-record');
        expect(_posts(api).single['direction'], paid ? 'paid' : 'received');
        expect(_posts(api).single['paise'], paise);
      });
    }

    for (final (name, to) in const [('nothing', 0), ('they owe', 35000)]) {
      shellTest('a retry after a lost reply sends the same, then $name', (
        tester,
      ) async {
        final api = _api(balances: [balance(rohanId, 'Rohan Mehta', -35000)])
          ..reply('POST', '/v1/settlements', [
            const FakeReply(500, {'error': 'x'}),
            FakeReply(201, settlementJson()),
          ]);
        await _open(tester, api);
        await _toConfirm(tester);
        await settleTap(tester, 'settle-record');
        await _push(tester, api, to);
        await settleTap(tester, 'settle-record');
        expect(_posts(api), hasLength(2));
        expect(_posts(api).last, _posts(api).first);
      });
    }

    shellTest('a lost reply to a trimmed settle-up is retried as sent', (
      tester,
    ) async {
      final api = _api(balances: [balance(rohanId, 'Rohan Mehta', -35000)])
        ..reply('POST', '/v1/settlements', [
          const FakeReply(500, {'error': 'x'}),
          FakeReply(201, settlementJson()),
        ]);
      await _open(tester, api);
      await settleType(tester, '500');
      await _toConfirmOver(tester);
      await settleTap(tester, 'settle-record');
      await _push(tester, api, -90000);
      await settleTap(tester, 'settle-record');
      expect(_posts(api).first['paise'], 35000);
      expect(_posts(api).last, _posts(api).first);
    });

    shellTest('a lost one-tap record is retried the same way round', (
      tester,
    ) async {
      final api = _api(balances: [balance(rohanId, 'Rohan Mehta', -35000)])
        ..reply('POST', '/v1/settlements', [
          const FakeReply(500, {'error': 'x'}),
          FakeReply(201, settlementJson()),
        ]);
      await _open(tester, api);
      await settleTap(tester, 'settle-quick');
      await _push(tester, api, 35000);
      expect(find.text('You paid Rohan'), findsOneWidget);
      await settleTap(tester, 'settle-quick');
      expect(_posts(api), hasLength(2));
      expect(_posts(api).last, _posts(api).first);
    });

    shellTest('a new amount after a lost reply follows the balance again', (
      tester,
    ) async {
      final api = _api(balances: [balance(rohanId, 'Rohan Mehta', -35000)])
        ..on('POST', '/v1/settlements', (_) => const FakeReply(500, {}));
      await _open(tester, api);
      await settleTap(tester, 'settle-quick');
      await _push(tester, api, 35000);
      await settleType(tester, '100');
      expect(find.text('Rohan paid you'), findsOneWidget);
    });

    shellTest('a refused record lets the balance speak again', (tester) async {
      final api = _api(balances: [balance(rohanId, 'Rohan Mehta', -35000)])
        ..on(
          'POST',
          '/v1/settlements',
          (_) => const FakeReply(400, {'error': 'x'}),
        );
      await _open(tester, api);
      await _toConfirm(tester);
      await settleTap(tester, 'settle-record');
      await _push(tester, api, -5000);
      // Over what is owed now: the extra is asked about.
      expect(_key('settle-over-carry'), findsOneWidget);
    });
  });

  group('2: leaving group settings while the name is sending', () {
    Future<(FakeApi, Completer<void>)> rename(WidgetTester tester) async {
      final gate = Completer<void>();
      final api = splitsApi()
        ..on(
          'PATCH',
          '/v1/groups/$flatId',
          (_) => FakeReply(200, groupDetail()),
        );
      await openSplits(tester, api, location: '/group/$flatId');
      await _tap(tester, find.byTooltip('Group settings'));
      await tester.enterText(find.byType(TextField).first, 'Flat 9');
      await tester.pump();
      api.gate = gate.future;
      return (api, gate);
    }

    void stillOnGroup() {
      expect(find.byTooltip('Group settings'), findsOneWidget);
      expect(_key('group-settings-save'), findsNothing);
    }

    shellTest('Back twice leaves once', (tester) async {
      final (_, gate) = await rename(tester);
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      stillOnGroup();
    });

    shellTest('Save waits with progress, and a Back beside it leaves once', (
      tester,
    ) async {
      final (_, gate) = await rename(tester);
      final save = _key('group-settings-save');
      await tester.tap(save);
      await tester.pump();
      expect(tester.widget<TextButton>(save).onPressed, isNull);
      expect(
        find.descendant(
          of: save,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Back'));
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      stillOnGroup();
    });
  });

  shellTest('2: Save on settings that never loaded just leaves', (
    tester,
  ) async {
    final api = splitsApi();
    await openSplits(tester, api, location: '/group/$flatId');
    api.on('GET', '/v1/groups/$flatId', (_) => const FakeReply(500, {}));
    _container(tester).invalidate(groupDetailProvider(flatId));
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip('Group settings'));
    await _tap(tester, _key('group-settings-save'));
    expect(_key('group-settings-save'), findsNothing);
  });

  group('3: the others share the rest again', () {
    const plan = SplitPlan(
      type: SplitType.exact,
      inputs: {'me': 25000, 'asha': 50000, 'bala': 25000},
      typed: {'asha'},
    );
    const ids = ['me', 'asha', 'bala'];

    test('when the total changes', () {
      expect(plan.rebased(120000, ids).inputs, {
        'me': 35000,
        'asha': 50000,
        'bala': 35000,
      });
    });

    test('when a person is added or taken off', () {
      expect(plan.rebased(100000, [...ids, 'cy']).inputs, {
        'me': 16667,
        'asha': 50000,
        'bala': 16667,
        'cy': 16666,
      });
      final less = plan.copyWith(inputs: {'me': 25000, 'asha': 50000});
      expect(less.rebased(100000, ['me', 'asha']).inputs, {
        'me': 50000,
        'asha': 50000,
      });
    });

    test('percent: a person added shares the rest, the total does not', () {
      const percent = SplitPlan(
        type: SplitType.percent,
        inputs: {'me': 5000, 'asha': 5000},
        typed: {'asha'},
      );
      expect(percent.rebased(1, ['me', 'asha']).inputs, percent.inputs);
      expect(percent.rebased(1, ids).inputs, {
        'me': 2500,
        'asha': 5000,
        'bala': 2500,
      });
    });

    test('with everyone typed nothing moves', () {
      final all = plan.copyWith(typed: ids.toSet());
      expect(all.rebased(120000, ids).inputs, plan.inputs);
      expect(computeSplit(total: 120000, ids: ids, plan: all).left, 20000);
    });

    test('typed rows over the total leave the others nothing', () {
      expect(plan.rebased(40000, ids).inputs, {
        'me': 0,
        'asha': 50000,
        'bala': 0,
      });
    });

    shellTest('on the form, a new total keeps what was typed', (tester) async {
      final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
      await openSplits(tester, api, location: '/split/new');
      final amount = find.widgetWithText(TextField, 'Amount (₹)');
      await tester.enterText(amount, '1000');
      await tester.pumpAndSettle();
      await _tap(tester, find.widgetWithText(FincyChip, 'Rohan Mehta'));
      await _tap(tester, find.widgetWithText(FincyChip, 'Priya Nair'));
      await _tap(tester, find.byType(SplitHowRow));
      await _tap(tester, _key('split-how-tab-1'));
      await splitPadType(tester, rohanId, '500');
      await _tap(tester, _key('split-how-done'));
      await tester.enterText(amount, '1200');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      final sent =
          api.requests.lastWhere((r) => r.path == '/v1/splits').body!
              as Map<String, Object?>;
      expect(
        {
          for (final s in sent['shares']! as List)
            (s as Map)['userId']: s['paise'],
        },
        {meId: 35000, rohanId: 50000, priyaId: 35000},
      );
    });
  });

  group('4: changing payments links what the picker says', () {
    shellTest('₹50 of a payment grows to the ₹120 the picker covers', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        messages: sampleMessages,
        clock: () => DateTime.utc(2026, 12, 12, 6),
      );
      final chai = await _chai(tester);
      var written = false;
      unawaited(
        _engine(tester)
            .setSettlementLinks('st1', {chai.id: const Paise(5000)})
            .whenComplete(() => written = true),
      );
      while (!written) {
        await _wait(tester);
      }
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
      expect(find.text('Covers it exactly.'), findsOneWidget);
      await settleTap(tester, 'settle-pick-use');
      await _wait(tester);
      final linked = await tester.runAsync(
        () => linkedPayments(_engine(tester), 'st1'),
      );
      expect(linked!.single.part, const Paise(12000));
      await _drain(tester);
    });
  });

  group('5: an extra step follows the balance', () {
    shellTest('it goes from under the confirm step, never negative', (
      tester,
    ) async {
      final api = _api();
      await _open(tester, api);
      await settleType(tester, '2000');
      await _toConfirmOver(tester);
      await _push(tester, api, 300000);
      await tester.tap(_key('splits-back'));
      await tester.pumpAndSettle();
      expect(_key('settle-over-carry'), findsNothing);
      expect(_key('settle-part-0'), findsOneWidget);
    });

    shellTest('there is never a second one', (tester) async {
      final api = _api();
      await _open(tester, api);
      await settleType(tester, '2000');
      await _toConfirmOver(tester);
      await _push(tester, api, 100000);
      expect(_key('settle-over-carry'), findsOneWidget);
      await tester.tap(_key('splits-back'));
      await tester.pumpAndSettle();
      expect(_key('settle-part-0'), findsOneWidget);
    });
  });

  group('6: a 409 for a settle-up deleted since', () {
    for (final (name, first) in [
      (
        'a changed retry',
        const FakeReply(409, {
          'error': 'client_id_reused',
          'settlementId': 'st1',
        }),
      ),
      ('the same retry', FakeReply(201, settlementJson(deleted: true))),
    ]) {
      shellTest('$name is sent again under a new id', (tester) async {
        final api = _api()
          ..reply('POST', '/v1/settlements', [
            first,
            FakeReply(201, settlementJson(id: 'st2')),
          ])
          ..on(
            'GET',
            '/v1/settlements/st1',
            (_) => FakeReply(200, settlementJson(deleted: true)),
          );
        await _open(tester, api);
        await settleTap(tester, 'settle-quick');
        final posts = _posts(api);
        expect(posts, hasLength(2));
        expect(posts.last['clientId'], isNot(posts.first['clientId']));
        expect(find.text('Settled with Rohan'), findsOneWidget);
      });
    }
  });
}

/// From the amount step, over what is owed, cutting the extra.
Future<void> _toConfirmOver(WidgetTester tester) async {
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-how-cash');
  await settleTap(tester, 'settle-next');
  await settleTap(tester, 'settle-over-trim');
  await settleTap(tester, 'settle-next');
}
