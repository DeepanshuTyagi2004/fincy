import 'dart:async';

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/splits/group_settings_sheet.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_button.dart';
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
import '../../support/amount_field.dart';

const _group = '/v1/groups/$flatId';

Future<void> _wait(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

FincyEngine _engine(WidgetTester tester) =>
    _container(tester).read(engineProvider);

Future<List<LedgerEntry>> _ledger(WidgetTester tester) async {
  await _wait(tester);
  return (await tester.runAsync(() => _engine(tester).watchLedger().first))!;
}

Future<LedgerEntry> _chai(WidgetTester tester) async =>
    (await _ledger(tester)).firstWhere((e) => e.counterparty == 'CHAI POINT');

Future<void> _link(WidgetTester tester, String id, int txnId, int paise) async {
  await tester.pumpAndSettle();
  var done = false;
  final write = _engine(tester)
      .setSettlementLinks(id, {txnId: Paise(paise)})
      .whenComplete(() => done = true);
  for (var i = 0; i < 50 && !done; i++) {
    await _wait(tester);
  }
  await write;
  await tester.pumpAndSettle();
}

/// Lets every engine write finish: one still under way when the engine closes
/// would hang the file.
void _test(String name, Future<void> Function(WidgetTester tester) body) =>
    shellTest(name, (tester) async {
      try {
        await body(tester);
      } finally {
        if (find.byType(Scaffold).evaluate().isNotEmpty) {
          var done = false;
          unawaited(
            _engine(tester).reclassify().whenComplete(() => done = true),
          );
          for (var i = 0; i < 50 && !done; i++) {
            await _wait(tester);
          }
        }
      }
    });

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _open(
  WidgetTester tester,
  FakeApi api,
  String location, {
  bool engine = true,
}) => openSplits(
  tester,
  api,
  location: location,
  messages: engine ? sampleMessages : const [],
  clock: () => DateTime.utc(2026, 12, 12, 6),
);

FakeReply _list(List<Object?> items) =>
    FakeReply(200, {'items': items, 'nextBefore': null});

Finder _chip(String name) => find.widgetWithText(PersonGridTile, name);

Future<void> _fillSplit(WidgetTester tester) async {
  await typeAmount(tester, '100');
  await _tap(tester, _chip('Rohan Mehta'));
}

/// Rohan's balance becomes [net], as a push after someone else's change does.
Future<void> _push(WidgetTester tester, FakeApi api, FakeReply reply) async {
  api.on('GET', '/v1/balances', (_) => reply);
  invalidateSplitsData(_container(tester).invalidate);
  await tester.pumpAndSettle();
}

void main() {
  _test('1. changing payments on one row of a divided settle-up links the '
      'whole of it', (tester) async {
    Map<String, Object?> row(String id, int paise, {String? groupId}) => {
      ...settlementJson(id: id, paid: true, paise: paise, groupId: groupId),
      'settleUpId': 'su1',
    };
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/settlements',
        (_) => _list([row('su1', 5000, groupId: flatId), row('st2', 3000)]),
      )
      ..on(
        'GET',
        '/v1/settlements/su1',
        (_) => FakeReply(200, row('su1', 8000)),
      );
    await _open(tester, api, '/person/$rohanId');
    final chai = await _chai(tester);
    await _link(tester, 'su1', chai.id, 8000);
    await _tap(tester, find.textContaining('Settled ₹50'));
    await _wait(tester);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Change payments'));
    await _wait(tester);
    await tester.pumpAndSettle();
    await settleTap(tester, 'settle-pick-use');
    expect((await _chai(tester)).settlementLinks, {'su1': const Paise(8000)});
  });

  _test('10. what this settle-up already holds still counts in its picker', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/settlements',
        (_) => _list([settlementJson(paid: true, paise: 12000)]),
      );
    await _open(tester, api, '/person/$rohanId');
    final chai = await _chai(tester);
    await _link(tester, 'st1', chai.id, 12000);
    await _tap(tester, find.textContaining('Settled ₹120'));
    await _tap(tester, find.text('Change payments'));
    expect(find.text('₹120 chosen'), findsOneWidget);
    expect(find.textContaining('₹0 left to use'), findsNothing);
  });

  _test('4. a push keeps the settle-up on its step and says the balance '
      'changed', (tester) async {
    final api = splitsApi();
    await _open(tester, api, '/settle/$rohanId');
    await settleTap(tester, 'settle-next');
    await _push(
      tester,
      api,
      FakeReply(200, [balance(rohanId, 'Rohan Mehta', 100000)]),
    );
    expect(find.byKey(const ValueKey('settle-how-cash')), findsOneWidget);
    expect(find.textContaining('The balance changed'), findsOneWidget);
    expect(find.textContaining('₹1,000'), findsOneWidget);
  });

  _test('4. a refresh that fails keeps the settle-up', (tester) async {
    final api = splitsApi();
    await _open(tester, api, '/settle/$rohanId');
    await settleTap(tester, 'settle-next');
    await _push(tester, api, const FakeReply(500, {'error': 'x'}));
    expect(find.byKey(const ValueKey('settle-how-cash')), findsOneWidget);
  });

  _test('4. the extra is asked again when the balance changes', (tester) async {
    final api = splitsApi();
    await _open(tester, api, '/settle/$rohanId');
    await settleType(tester, '2000');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-cash');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-over-carry');
    await settleTap(tester, 'settle-next');
    await _push(
      tester,
      api,
      FakeReply(200, [balance(rohanId, 'Rohan Mehta', 100000)]),
    );
    expect(find.byKey(const ValueKey('settle-record')), findsNothing);
    expect(find.byKey(const ValueKey('settle-over-carry')), findsOneWidget);
  });

  _test('9. with nothing owed, what follows a recorded payment is owed back', (
    tester,
  ) async {
    final detail = groupDetail()
      ..['balances'] = [balance(rohanId, 'Rohan Mehta', 0)];
    final api = splitsApi(detail: detail);
    await _open(tester, api, '/settle/$rohanId?group=$flatId');
    await settleType(tester, '500');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-cash');
    await settleTap(tester, 'settle-next');
    expect(find.textContaining('You now owe Rohan ₹500'), findsOneWidget);
    expect(find.text('All square'), findsNothing);
  });

  _test('7. a 409 with the saved id links exactly that settle-up', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'POST',
        '/v1/settlements',
        (_) => const FakeReply(409, {
          'error': 'client_id_reused',
          'settlementId': 'st9',
        }),
      )
      // Filed under a group (6), and not the one a guess would take.
      ..on(
        'GET',
        '/v1/settlements/st9',
        (_) => FakeReply(
          200,
          settlementJson(id: 'st9', paid: true, paise: 5000, groupId: flatId),
        ),
      )
      ..on(
        'GET',
        '/v1/settlements',
        (_) => _list([settlementJson(id: 'st2', paid: true, paise: 12000)]),
      );
    await _open(tester, api, '/settle/$priyaId');
    final chai = await _chai(tester);
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-bank');
    await _tap(tester, find.byKey(ValueKey('settle-pay-${chai.id}')).first);
    await settleTap(tester, 'settle-pick-use');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-record');
    expect((await _chai(tester)).settlementLinks, {'st9': const Paise(5000)});
  });

  _test('7. a 409 with no id says the payments were not linked', (
    tester,
  ) async {
    Map<String, Object?>? sent;
    final api = splitsApi();
    await _open(tester, api, '/settle/$priyaId');
    final chai = await _chai(tester);
    api
      ..on('POST', '/v1/settlements', (r) {
        sent = r.body! as Map<String, Object?>;
        return const FakeReply(409, {'error': 'client_id_reused'});
      })
      // What a guess would have taken.
      ..on(
        'GET',
        '/v1/settlements',
        (_) => _list([
          {
            ...settlementJson(id: 'st2', paid: true, paise: 12000),
            'paise': sent!['paise'],
            'occurredOn': sent!['occurredOn'],
          },
        ]),
      );
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-how-bank');
    await _tap(tester, find.byKey(ValueKey('settle-pay-${chai.id}')).first);
    await settleTap(tester, 'settle-pick-use');
    await settleTap(tester, 'settle-next');
    await settleTap(tester, 'settle-record');
    expect((await _chai(tester)).settlementLinks, isEmpty);
    expect(find.textContaining('the payments were not linked'), findsOneWidget);
  });

  shellTest('8. Save stays with the error and tries again; a second back '
      'discards', (tester) async {
    final api = splitsApi()
      ..on('PATCH', _group, (_) => const FakeReply(500, {'error': 'x'}));
    await openSplits(tester, api, location: '/group/$flatId');
    await _tap(tester, find.byTooltip('Group settings'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Group name'),
      'Flat 303',
    );
    final save = find.byKey(const ValueKey('group-settings-save'));
    await _tap(tester, save);
    expect(find.byType(GroupSettingsSheet), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    await _tap(tester, save);
    expect(find.byType(GroupSettingsSheet), findsOneWidget);
    expect(api.count('PATCH', _group), 2);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GroupSettingsSheet), findsNothing);
    expect(api.count('PATCH', _group), 2);
  });

  shellTest('8. back with a rename that fails stays and says so', (
    tester,
  ) async {
    final api = splitsApi()
      ..on('PATCH', _group, (_) => const FakeReply(500, {'error': 'x'}));
    await openSplits(tester, api, location: '/group/$flatId');
    await _tap(tester, find.byTooltip('Group settings'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Group name'),
      'Flat 303',
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GroupSettingsSheet), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(api.count('PATCH', _group), 1);
  });

  shellTest('3. every row of a saved exact split counts as typed', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/splits/e1',
        (_) => FakeReply(200, {
          ...expense(),
          'occurredOn': '2026-12-05',
          'deleted': false,
          'fileIds': <String>[],
        }),
      );
    await openSplits(tester, api, location: '/group/$flatId');
    await _tap(tester, find.text('BESCOM electricity'));
    await _tap(tester, find.byKey(const ValueKey('detail-edit')));
    await _tap(tester, find.textContaining('by exact amounts'));
    String text(String id) => splitAmountText(tester, id);
    final before = {
      for (final id in [rohanId]) id: text(id),
    };
    await splitPadType(tester, 'me', '1');
    expect({
      for (final id in [rohanId]) id: text(id),
    }, before);
  });

  shellTest('11. a send that fails after the wait does not ask for another', (
    tester,
  ) async {
    final api = splitsApi()
      ..reply('POST', '/v1/splits', const [
        FakeReply(409, {'error': 'countdown_required'}),
        FakeReply(500, {'error': 'x'}),
        splitSaved,
      ])
      ..on(
        'POST',
        '/v1/splits/ticket',
        (_) => const FakeReply(200, {'ticket': 'tk-1'}),
      );
    await openSplits(tester, api, location: '/split/new');
    await _fillSplit(tester);
    await _tap(tester, find.text('Save split'));
    await tester.pump(const Duration(seconds: 10));
    await tester.tap(find.widgetWithText(FincyButton, 'Save split'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save split'));
    expect(api.count('POST', '/v1/splits/ticket'), 1);
    final last = api.requests.lastWhere((r) => r.path == '/v1/splits').body!;
    expect((last as Map)['ticket'], 'tk-1');
  });

  shellTest('12. a person added after exact amounts is named before saving', (
    tester,
  ) async {
    final api = splitsApi()..reply('POST', '/v1/splits', const [splitSaved]);
    await openSplits(tester, api, location: '/split/new');
    await _fillSplit(tester);
    await _tap(tester, find.text('Paid by you · split equally'));
    await showWays(tester);
    await _tap(tester, find.byKey(const ValueKey('split-how-tab-1')));
    // Every row typed: nothing is left to share with someone added.
    await splitPadType(tester, 'me', '60');
    await splitPadType(tester, rohanId, '40');
    await _tap(tester, find.byKey(const ValueKey('split-how-done')));
    await _tap(tester, _chip('Priya Nair'));
    await _tap(tester, find.text('Save split'));
    expect(find.textContaining('Priya Nair has no share'), findsOneWidget);
    expect(api.count('POST', '/v1/splits'), 0);
    // Fix it: back to How.
    await _tap(tester, find.text('Change the split'));
    expect(find.byKey(const ValueKey('split-how-done')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Save split'));
    await _tap(tester, find.text('Save without them'));
    expect(api.count('POST', '/v1/splits'), 1);
  });
}
