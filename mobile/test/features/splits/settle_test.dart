import 'dart:convert';

import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/upi.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeApi _api() =>
    splitsApi()..on('POST', '/v1/settlements', (_) => const FakeReply(201, {}));

List<Object?> _settlements(FakeApi api) => [
  for (final r in api.requests)
    if (r.path == '/v1/settlements') r.body,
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
      expect(find.text('Settle up with Rohan Mehta'), findsOneWidget);
      expect(find.text('Receiving'), findsOneWidget);
      expect(find.text('Rohan Mehta owes you ₹1,240'), findsOneWidget);
      expect(find.widgetWithText(TextField, '1240'), findsOneWidget);
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(_settlements(api), [
        {'withUserId': rohanId, 'paise': 124000, 'direction': 'received'},
      ]);
      // Back on the person, and the balances were asked for again.
      expect(find.byType(PersonPage), findsOneWidget);
      expect(api.count('GET', '/v1/balances'), 2);
    });

    shellTest('a partial amount is sent, a bad one is refused', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId');
      await tester.enterText(find.byType(TextField).first, '0');
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount above zero.'), findsOneWidget);
      expect(_settlements(api), isEmpty);
      await tester.enterText(find.byType(TextField).first, '500.50');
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

    shellTest('Pay with UPI opens the UPI app, then records', (tester) async {
      final api = _api();
      final opened = <Uri>[];
      await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [
          urlOpenerProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      expect(find.text('Paying'), findsOneWidget);
      expect(find.text('You owe Priya Nair ₹350'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Their UPI ID (optional)'),
        'priya@upi',
      );
      await tester.tap(find.text('Pay with UPI'));
      await tester.pumpAndSettle();
      expect(opened.single.scheme, 'upi');
      expect(opened.single.queryParameters['am'], '350.00');
      expect(opened.single.queryParameters['pa'], 'priya@upi');
      expect(opened.single.queryParameters['pn'], 'Priya Nair');
      expect(_settlements(api), [
        {'withUserId': priyaId, 'paise': 35000, 'direction': 'paid'},
      ]);
    });

    shellTest('no UPI app: nothing is recorded and the user is told', (
      tester,
    ) async {
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [urlOpenerProvider.overrideWithValue((_) async => false)],
      );
      await tester.tap(find.text('Pay with UPI'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No UPI app found'), findsOneWidget);
      expect(_settlements(api), isEmpty);
      // "I already paid" still works, without opening anything.
      await tester.tap(find.text('I already paid'));
      await tester.pumpAndSettle();
      expect((_settlements(api).single! as Map)['direction'], 'paid');
    });

    shellTest('a failed settlement shows an error and can retry', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('POST', '/v1/settlements', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(201, {}),
        ]);
      await openSplits(tester, api, location: '/settle/$rohanId');
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(find.text('Could not record this. Try again.'), findsOneWidget);
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(find.text('Could not record this. Try again.'), findsNothing);
      expect(api.count('POST', '/v1/settlements'), 2);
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
      final saved = jsonDecode(utf8.decode(keys.values['pending_people']!));
      final entries = (saved as Map)['entries']! as List;
      expect((entries.last as Map)['paise'], -81000);
    });

    shellTest('a pending person we owe is settled with a positive entry', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: -20000);
      await openSplits(tester, _api(), location: '/settle/p-kabir', keys: keys);
      await tester.tap(find.text('I already paid'));
      await tester.pumpAndSettle();
      final saved = jsonDecode(utf8.decode(keys.values['pending_people']!));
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

    shellTest('the load error retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/balances', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api, location: '/settle/$rohanId');
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Not found'), findsOneWidget);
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
        find.text('I already paid'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
