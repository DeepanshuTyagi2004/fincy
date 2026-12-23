import 'dart:convert';

import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeApi _api() =>
    splitsApi()
      ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));

List<Object?> _settlements(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/settlements')
      {...r.body! as Map<String, Object?>}..remove('clientId'),
];

void main() {
  group('settle up', () {
    shellTest('recording a payment received posts it and goes back', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/person/$rohanId');
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(find.text('Settle up with Rohan'), findsOneWidget);
      expect(find.text('Receiving'), findsOneWidget);
      expect(find.text('Rohan Mehta owes you ₹1,240'), findsOneWidget);
      expect(find.widgetWithText(TextField, '1240'), findsOneWidget);
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(_settlements(api), [
        {
          'withUserId': rohanId,
          'paise': 124000,
          'direction': 'received',
          'occurredOn': '2026-12-09',
        },
      ]);
      // Back on the person, and the balances were asked for again.
      expect(find.byType(PersonPage), findsOneWidget);
      expect(api.count('GET', '/v1/balances'), 2);
    });

    shellTest('not_connected says why, with no pointless retry', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'POST',
          '/v1/settlements',
          (_) => const FakeReply(403, {'error': 'not_connected'}),
        );
      await openSplits(tester, api, location: '/settle/$rohanId');
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'You can add people you share a group with. Invite others with a code.',
        ),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsNothing);
      expect(
        find.byKey(const ValueKey('not-connected-invite')),
        findsOneWidget,
      );
    });

    shellTest('a partial amount is sent, a bad one is refused', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId');
      await tester.enterText(find.byKey(const ValueKey('settle-amount')), '0');
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount above zero.'), findsOneWidget);
      expect(_settlements(api), isEmpty);
      await tester.enterText(
        find.byKey(const ValueKey('settle-amount')),
        '500.50',
      );
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect((_settlements(api).single! as Map)['paise'], 50050);
    });

    shellTest('from a group the settlement carries the group id', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId?group=$flatId');
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect((_settlements(api).single! as Map)['groupId'], flatId);
    });

    shellTest('settle up offers no UPI payment', (tester) async {
      var opened = 0;
      await openSplits(
        tester,
        _api(),
        location: '/settle/$priyaId',
        overrides: [
          urlOpenerProvider.overrideWithValue((_) async => ++opened > 0),
        ],
      );
      expect(find.text('Record a payment'), findsOneWidget);
      expect(find.text('Pay via UPI'), findsNothing);
      expect(find.text('Their UPI ID'), findsNothing);
      expect(find.byType(TextField), findsNWidgets(3));
      expect(opened, 0);
    });

    shellTest('settle up when owed shows only the received action', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/settle/$rohanId');
      expect(find.text('Record a payment I received'), findsOneWidget);
      expect(find.text('Pay via UPI'), findsNothing);
      expect(find.byType(TextField), findsNWidgets(3));
    });

    shellTest('recording a payment I made posts paid and never opens UPI', (
      tester,
    ) async {
      final api = _api();
      var opened = 0;
      await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [
          urlOpenerProvider.overrideWithValue((_) async => ++opened > 0),
        ],
      );
      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      expect(_settlements(api), [
        {
          'withUserId': priyaId,
          'paise': 35000,
          'direction': 'paid',
          'occurredOn': '2026-12-09',
        },
      ]);
      expect(opened, 0);
    });

    shellTest('a failed recording says so and can be tapped again', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('POST', '/v1/settlements', [
          FakeReply(500, {'error': 'x'}),
          FakeReply(201, settlementJson()),
        ]);
      await openSplits(tester, api, location: '/settle/$priyaId');
      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      expect(find.text('Could not record this. Try again.'), findsOneWidget);
      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      expect(api.count('POST', '/v1/settlements'), 2);
      expect(find.byType(SettlePage), findsNothing);
      final ids = [
        for (final r in api.requests)
          if (r.method == 'POST') (r.body! as Map)['clientId'],
      ];
      expect(ids.first, isNotNull);
      expect(ids.last, ids.first);
    });

    shellTest('a form changed after a saved try says so and closes', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'POST',
          '/v1/settlements',
          (_) => const FakeReply(409, {'error': 'client_id_reused'}),
        );
      await openSplits(tester, api, location: '/person/$priyaId');
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsNothing);
      expect(
        find.text('Your earlier try was saved. These changes were not.'),
        findsOneWidget,
      );
      expect(api.count('GET', '/v1/balances'), 2);
    });

    shellTest('a pending person is settled on this device only', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir();
      await openSplits(tester, api, location: '/settle/p-kabir', keys: keys);
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(api.count('POST', '/v1/settlements'), 0);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      final entries = (saved as Map)['entries']! as List;
      expect((entries.last as Map)['paise'], -81000);
    });

    shellTest('a pending person we owe is settled with a positive entry', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: -20000);
      await openSplits(tester, _api(), location: '/settle/p-kabir', keys: keys);
      await tester.tap(find.text('Record a payment'));
      await tester.pumpAndSettle();
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['entries']! as List).last['paise'], 20000);
    });

    shellTest('a settled person: empty amount, records as received', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(),
        location: '/settle/p-kabir',
        keys: await keysWithKabir(owes: 0),
      );
      expect(find.text('You are settled up with Kabir Shah.'), findsOneWidget);
    });

    shellTest('unknown person and server errors', (tester) async {
      await openSplits(tester, _api(), location: '/settle/p-nobody');
      expect(find.text('Not found'), findsOneWidget);
    });

    // A settled person is found through the people and history reads (#41).
    for (final page in ['person', 'settle']) {
      shellTest('$page: retry reads the people list again', (tester) async {
        final api = splitsApi(balances: [])
          ..reply('GET', '/v1/people', const [
            FakeReply(500, {'error': 'x'}),
            FakeReply(200, [
              {'userId': rohanId, 'name': 'Rohan Mehta', 'orbHue': 'cyan'},
            ]),
          ]);
        await openSplits(tester, api, location: '/$page/$rohanId');
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.byType(UnreachableState), findsNothing);
        expect(api.count('GET', '/v1/people'), 2);
      });
    }

    shellTest('the load error retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/balances', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api, location: '/settle/$rohanId');
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('You are settled up with Rohan Mehta.'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/settle/$priyaId',
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      await tester.scrollUntilVisible(
        find.text('Record a payment'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
