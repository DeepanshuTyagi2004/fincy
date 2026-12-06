import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/routes.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/splits/pending_settle.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/features/splits/upi.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart' show settleReal;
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

    Future<void> enterVpa(WidgetTester tester, String vpa) async {
      await tester.enterText(
        find.widgetWithText(TextField, 'Their UPI ID'),
        vpa,
      );
      await tester.pumpAndSettle();
    }

    FincyButton button(WidgetTester tester, String label) =>
        tester.widget<FincyButton>(find.widgetWithText(FincyButton, label));

    shellTest('Pay via UPI needs a valid UPI ID', (tester) async {
      await openSplits(tester, _api(), location: '/settle/$priyaId');
      expect(find.text('Paying'), findsOneWidget);
      expect(find.text('You owe Priya Nair ₹350'), findsOneWidget);
      expect(find.textContaining('name@bank'), findsOneWidget);
      expect(button(tester, 'Pay via UPI').onPressed, isNull);
      await enterVpa(tester, 'priya@');
      expect(button(tester, 'Pay via UPI').onPressed, isNull);
      await enterVpa(tester, 'priya@okbank');
      expect(button(tester, 'Pay via UPI').onPressed, isNotNull);
      expect(find.textContaining('name@bank'), findsNothing);
      // Recording without UPI is always there.
      expect(button(tester, 'Record a payment').onPressed, isNotNull);
    });

    shellTest('Pay via UPI opens the app, asks, then records on yes', (
      tester,
    ) async {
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
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      expect(opened.single.queryParameters, {
        'pa': 'priya@okbank',
        'pn': 'Priya Nair',
        'am': '350.00',
        'cu': 'INR',
        'tn': 'Fincy settle up',
      });
      // Opening the app records nothing yet.
      expect(find.text('Did you pay ₹350.00 to Priya Nair?'), findsOneWidget);
      expect(_settlements(api), isEmpty);
      await tester.tap(find.text('Yes, I paid'));
      await tester.pumpAndSettle();
      expect(_settlements(api), [
        {'withUserId': priyaId, 'paise': 35000, 'direction': 'paid'},
      ]);
    });

    shellTest('the lock is off while the UPI app is open, and back after', (
      tester,
    ) async {
      final api = _api();
      final keys = await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [urlOpenerProvider.overrideWithValue((_) async => true)],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettlePage)),
      );
      expect(container.read(lockSuspendedProvider), isFalse);
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      expect(container.read(lockSuspendedProvider), isTrue);
      final stored = await PendingSettleStore(keys).read();
      expect((stored?.personId, stored?.paise), (priyaId, 35000));
      await tester.tap(find.text('No, not yet'));
      await tester.pumpAndSettle();
      expect(container.read(lockSuspendedProvider), isFalse);
      expect(await PendingSettleStore(keys).read(), isNull);
    });

    shellTest('a question left open is asked again when Home opens', (
      tester,
    ) async {
      final api = _api();
      final keys = MemoryKeyStore();
      await PendingSettleStore(keys).write(
        const PendingSettle(
          personId: priyaId,
          name: 'Priya Nair',
          paise: 35000,
        ),
      );
      await openSplits(tester, api, location: '/home', keys: keys);
      await tester.pumpAndSettle();
      expect(find.text('Did you pay ₹350.00 to Priya Nair?'), findsOneWidget);
      await tester.tap(find.text('Yes, I paid'));
      await tester.pumpAndSettle();
      expect(_settlements(api), [
        {'withUserId': priyaId, 'paise': 35000, 'direction': 'paid'},
      ]);
      expect(await PendingSettleStore(keys).read(), isNull);
    });

    shellTest('a stored question for someone else is left alone', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await PendingSettleStore(keys).write(
        const PendingSettle(
          personId: priyaId,
          name: 'Priya Nair',
          paise: 35000,
        ),
      );
      await openSplits(
        tester,
        _api(),
        location: '/settle/$rohanId',
        keys: keys,
      );
      expect(find.textContaining('Did you pay'), findsNothing);
      expect((await PendingSettleStore(keys).read())?.personId, priyaId);
    });

    shellTest('a question for a person who is gone is dropped, once', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await PendingSettleStore(
        keys,
      ).write(const PendingSettle(personId: 'ghost', name: 'Gone', paise: 100));
      await openSplits(tester, _api(), location: '/home', keys: keys);
      await tester.pumpAndSettle();
      await settleReal(tester);
      expect(find.text('Did you pay'), findsNothing);
      expect(await PendingSettleStore(keys).read(), isNull);
      // The next start opens Home alone.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await openSplits(tester, _api(), location: '/home', keys: keys);
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsNothing);
    });

    shellTest('no UPI app releases the lock and clears the question', (
      tester,
    ) async {
      final keys = await openSplits(
        tester,
        _api(),
        location: '/settle/$priyaId',
        overrides: [urlOpenerProvider.overrideWithValue((_) async => false)],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettlePage)),
      );
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      expect(container.read(lockSuspendedProvider), isFalse);
      expect(await PendingSettleStore(keys).read(), isNull);
    });

    shellTest('leaving while the UPI app is open frees the lock', (
      tester,
    ) async {
      final api = _api();
      final gate = Completer<bool>();
      final keys = await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [urlOpenerProvider.overrideWithValue((_) => gate.future)],
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(SettlePage)),
      );
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pump();
      expect(container.read(lockSuspendedProvider), isTrue);
      // The page goes away (a restart would do the same) before the answer.
      GoRouter.of(tester.element(find.byType(SettlePage))).go(Routes.splits);
      await tester.pumpAndSettle();
      gate.complete(true);
      await tester.pumpAndSettle();
      expect(container.read(lockSuspendedProvider), isFalse);
      expect(await PendingSettleStore(keys).read(), isNotNull);
    });

    shellTest('answering no records nothing', (tester) async {
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [urlOpenerProvider.overrideWithValue((_) async => true)],
      );
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No, not yet'));
      await tester.pumpAndSettle();
      expect(_settlements(api), isEmpty);
      expect(find.byType(SettlePage), findsOneWidget);
      expect(button(tester, 'Pay via UPI').onPressed, isNotNull);
    });

    for (final throws in [false, true]) {
      shellTest('no UPI app (throws: $throws): nothing is recorded', (
        tester,
      ) async {
        final api = _api();
        await openSplits(
          tester,
          api,
          location: '/settle/$priyaId',
          overrides: [
            urlOpenerProvider.overrideWithValue(
              (_) async => throws ? throw StateError('no app') : false,
            ),
          ],
        );
        await enterVpa(tester, 'priya@okbank');
        await tester.tap(find.text('Pay via UPI'));
        await tester.pumpAndSettle();
        expect(find.textContaining('No UPI app found'), findsOneWidget);
        expect(find.textContaining('Did you pay'), findsNothing);
        expect(_settlements(api), isEmpty);
      });
    }

    shellTest('Pay via UPI refuses a zero amount before opening anything', (
      tester,
    ) async {
      var opened = 0;
      await openSplits(
        tester,
        _api(),
        location: '/settle/$priyaId',
        overrides: [
          urlOpenerProvider.overrideWithValue((_) async => ++opened > 0),
        ],
      );
      await enterVpa(tester, 'priya@okbank');
      await tester.enterText(find.widgetWithText(TextField, '350'), '0');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      expect(find.text('Enter an amount above zero.'), findsOneWidget);
      expect(opened, 0);
    });

    shellTest('Record a payment without UPI posts paid and never opens UPI', (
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
        {'withUserId': priyaId, 'paise': 35000, 'direction': 'paid'},
      ]);
      expect(opened, 0);
    });

    shellTest('a failed recording after UPI only offers Try again', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('POST', '/v1/settlements', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(201, {}),
        ]);
      var opened = 0;
      await openSplits(
        tester,
        api,
        location: '/settle/$priyaId',
        overrides: [
          urlOpenerProvider.overrideWithValue((_) async => ++opened > 0),
        ],
      );
      await enterVpa(tester, 'priya@okbank');
      await tester.tap(find.text('Pay via UPI'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes, I paid'));
      await tester.pumpAndSettle();
      expect(find.text('Could not record this. Try again.'), findsOneWidget);
      // The UPI app cannot be opened again for this payment.
      expect(find.text('Pay via UPI'), findsNothing);
      expect(find.text('Record a payment'), findsNothing);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(api.count('POST', '/v1/settlements'), 2);
      expect(opened, 1);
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
        find.text('Record a payment'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
