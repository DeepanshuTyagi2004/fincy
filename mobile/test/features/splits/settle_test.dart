import 'dart:convert';

import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/features/splits/save_tries.dart';
import 'package:fincy/features/splits/url_opener.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeApi _api() =>
    splitsApi()
      ..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));

class _NoTries extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) async =>
      name == saveTriesKey ? throw StateError('locked') : super.read(name);

  @override
  Future<void> write(String name, List<int> value) async => name == saveTriesKey
      ? throw StateError('locked')
      : super.write(name, value);
}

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
      expect(find.text('Rohan paid you'), findsOneWidget);
      expect(find.text('Rohan owes ₹1,240. This settles it.'), findsOneWidget);
      expect(settleAmount(tester), contains('1,240'));
      await settleCash(tester);
      expect(_settlements(api), [
        {
          'withUserId': rohanId,
          'paise': 124000,
          'direction': 'received',
          'occurredOn': '2026-12-09',
          'note': 'Cash ₹1,240',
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
      await settleCash(tester);
      expect(
        find.text(
          'You can only split with people in a group with you or who accepted '
          'your request. Create a group to invite them.',
        ),
        findsOneWidget,
      );
      expect(find.text('Try again'), findsNothing);
      expect(
        find.byKey(const ValueKey('not-connected-invite')),
        findsOneWidget,
      );
    });

    shellTest('paying all but a few paise reads as settled (#257)', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'GET',
          '/v1/balances',
          (_) => FakeReply(200, [balance(rohanId, 'Rohan Mehta', 124033)]),
        );
      await openSplits(tester, api, location: '/settle/$rohanId');
      for (final typed in ['1240', '1240.60']) {
        await settleType(tester, typed);
        expect(find.textContaining('₹0'), findsNothing);
        expect(find.textContaining('stays open'), findsNothing);
      }
    });

    shellTest('parts a few paise over are not asked about (#257)', (
      tester,
    ) async {
      final api = splitsApi(
        balances: [balance(rohanId, 'Rohan Mehta', 124000)],
      );
      await openSplits(tester, api, location: '/settle/$rohanId');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await settleTap(tester, 'settle-add-other');
      await settleTap(tester, 'settle-other-upi');
      await settleType(tester, '0.27');
      await settleTap(tester, 'settle-part-save');
      await settleTap(tester, 'settle-next');
      expect(find.byKey(const ValueKey('settle-over-carry')), findsNothing);
      expect(find.byKey(const ValueKey('settle-record')), findsOneWidget);
    });

    shellTest('a partial amount is sent, a bad one is refused', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId');
      await settleType(tester, '0');
      final next = find.byKey(const ValueKey('settle-next'));
      expect(tester.widget<FincyButton>(next).onPressed, isNull);
      await settleType(tester, '500.50');
      expect(find.text('Out of ₹1,240. ₹740 stays open.'), findsOneWidget);
      await settleCash(tester);
      expect((_settlements(api).single! as Map)['paise'], 50050);
    });

    shellTest('from a group the settlement carries the group id', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId?group=$flatId');
      await settleCash(tester);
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
      expect(find.text('You paid Priya'), findsOneWidget);
      await settleTap(tester, 'settle-next');
      expect(find.text('Pay via UPI'), findsNothing);
      expect(find.text('Their UPI ID'), findsNothing);
      await settleTap(tester, 'settle-how-cash');
      await settleTap(tester, 'settle-next');
      expect(
        find.text('Fincy only records this. No money moves.'),
        findsOneWidget,
      );
      expect(opened, 0);
    });

    shellTest('settle up when owed says they paid', (tester) async {
      await openSplits(tester, _api(), location: '/settle/$rohanId');
      expect(find.text('Rohan paid you'), findsOneWidget);
      expect(find.text('You paid Rohan'), findsNothing);
      expect(find.text('Pay via UPI'), findsNothing);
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
      await settleCash(tester);
      expect(_settlements(api), [
        {
          'withUserId': priyaId,
          'paise': 35000,
          'direction': 'paid',
          'occurredOn': '2026-12-09',
          'note': 'Cash ₹350',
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
      await settleCash(tester);
      expect(find.text('Could not record this. Try again.'), findsOneWidget);
      await settleCash(tester);
      expect(api.count('POST', '/v1/settlements'), 2);
      expect(find.byType(SettlePage), findsNothing);
      final ids = [
        for (final r in api.requests)
          if (r.method == 'POST') (r.body! as Map)['clientId'],
      ];
      expect(ids.first, isNotNull);
      expect(ids.last, ids.first);
    });

    /// Opens Rohan's settle page from the person page, records, and returns
    /// the client id that was sent.
    Future<Object?> record(WidgetTester tester, FakeApi api) async {
      if (find.byType(SettlePage).evaluate().isEmpty) {
        // Lets a snack over the button go.
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Settle up'));
        await tester.pumpAndSettle();
      }
      await settleCash(tester);
      final sent = api.requests.lastWhere(
        (r) => r.method == 'POST' && r.path == '/v1/settlements',
      );
      return (sent.body! as Map)['clientId'];
    }

    final saved = FakeReply(201, settlementJson());
    const lost = FakeReply(500, {'error': 'x'});

    shellTest('a reopened form repeats the id until the server answers', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('POST', '/v1/settlements', [lost, lost, saved, saved]);
      final keys = await openSplits(tester, api, location: '/person/$rohanId');
      final first = await record(tester, api);
      await settleClose(tester);
      expect(await record(tester, api), first);
      await settleClose(tester);
      // The app was killed in between: the id is on the device.
      await tester.pumpWidget(const SizedBox());
      await openSplits(tester, api, location: '/person/$rohanId', keys: keys);
      expect(await record(tester, api), first);
      // Answered: the next settle-up of the same amount is a new one.
      expect(await record(tester, api), isNot(first));
    });

    for (final (status, code) in const [
      (400, 'bad_request'),
      (409, 'client_id_reused'),
    ]) {
      shellTest('a $status answers for the id: the next form has its own', (
        tester,
      ) async {
        final api = splitsApi()
          ..reply('POST', '/v1/settlements', [
            lost,
            FakeReply(status, {'error': code}),
            saved,
          ]);
        await openSplits(tester, api, location: '/person/$rohanId');
        final first = await record(tester, api);
        await settleClose(tester);
        expect(await record(tester, api), first);
        if (find.byType(SettlePage).evaluate().isNotEmpty) {
          await settleClose(tester);
        }
        expect(await record(tester, api), isNot(first));
      });
    }

    // Refused before the server looked the id up: the first try may be saved.
    for (final status in [408, 429]) {
      shellTest('a $status does not answer for the id', (tester) async {
        final api = splitsApi()
          ..reply('POST', '/v1/settlements', [
            lost,
            FakeReply(status, const {'error': 'x'}),
            FakeReply(status, const {'error': 'x'}),
            saved,
          ]);
        await openSplits(tester, api, location: '/person/$rohanId');
        final first = await record(tester, api);
        await settleClose(tester);
        await record(tester, api);
        await settleClose(tester);
        expect(await record(tester, api), first);
      });
    }

    shellTest('a lost reply in a group does not reuse its id outside it', (
      tester,
    ) async {
      final api = splitsApi()..reply('POST', '/v1/settlements', [lost]);
      await openSplits(tester, api, location: '/person/$rohanId');
      Future<Object?> from(String location) async {
        GoRouter.of(tester.element(find.byType(Scaffold).first)).push(location);
        await tester.pumpAndSettle();
        await settleCash(tester);
        await settleClose(tester);
        return (api.requests.lastWhere((r) => r.method == 'POST').body!
            as Map)['clientId'];
      }

      final inGroup = await from('/settle/$rohanId?group=$flatId');
      expect(await from('/settle/$rohanId'), isNot(inGroup));
      expect(await from('/settle/$rohanId?group=$flatId'), inGroup);
    });

    shellTest('an id an older app kept for a person is still sent', (
      tester,
    ) async {
      final api = _api();
      final keys = MemoryKeyStore()
        ..values[dataOwnerKeyName] = meId.codeUnits
        ..values[saveTriesKey] = utf8.encode(jsonEncode({rohanId: 'old-id'}));
      await openSplits(tester, api, location: '/settle/$rohanId', keys: keys);
      await settleCash(tester);
      expect(
        api.requests.lastWhere((r) => r.method == 'POST').body,
        containsPair('clientId', 'old-id'),
      );
    });

    shellTest('an amount above the server limit cannot be sent', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId');
      await settleType(tester, '20000000');
      expect(find.textContaining('₹1,00,00,000'), findsWidgets);
      expect(
        tester
            .widget<FincyButton>(find.byKey(const ValueKey('settle-next')))
            .onPressed,
        isNull,
      );
    });

    shellTest('parts that together pass the server limit are not sent', (
      tester,
    ) async {
      final api = splitsApi(
        balances: [balance(rohanId, 'Rohan Mehta', 1000000000)],
      );
      await openSplits(tester, api, location: '/settle/$rohanId');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-how-cash');
      await settleTap(tester, 'settle-add-other');
      await settleTap(tester, 'settle-other-upi');
      await settleType(tester, '1');
      await settleTap(tester, 'settle-part-save');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-over-carry');
      await settleTap(tester, 'settle-next');
      await settleTap(tester, 'settle-record');
      expect(find.textContaining('The most you can split'), findsOneWidget);
      expect(api.count('POST', '/v1/settlements'), 0);
    });

    test('which failures answer for the id', () {
      for (final status in [400, 403, 404, 409]) {
        expect(answersClientId(ApiException(status)), isTrue);
      }
      for (final status in [0, 401, 408, 429, 500, 503]) {
        expect(answersClientId(ApiException(status)), isFalse);
      }
    });

    shellTest('wiping local data forgets the unanswered ids', (tester) async {
      final api = splitsApi()..reply('POST', '/v1/settlements', [lost]);
      final keys = await openSplits(tester, api, location: '/person/$rohanId');
      await record(tester, api);
      expect(keys.values[saveTriesKey], isNotEmpty);
      final wipe = FutureProvider<void>(wipeLocalData);
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(SettlePage)),
      );
      await tester.runAsync(() => scope.read(wipe.future));
      expect(keys.values[saveTriesKey], isEmpty);
    });

    shellTest('a key store that fails does not stop a settle-up', (
      tester,
    ) async {
      final keys = _NoTries()..values[dataOwnerKeyName] = meId.codeUnits;
      final api = _api();
      await openSplits(tester, api, location: '/settle/$rohanId', keys: keys);
      await settleCash(tester);
      expect(_settlements(api), hasLength(1));
      expect(find.byType(SettlePage), findsNothing);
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
      await settleCash(tester);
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
      await tester.tap(find.text('Record a payment I made'));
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
      for (final key in ['settle-next', 'settle-how-cash', 'settle-next']) {
        expect(tester.takeException(), isNull);
        await settleTap(tester, key);
      }
      expect(tester.takeException(), isNull);
      expect(find.byKey(const ValueKey('settle-record')), findsOneWidget);
    });
  });
}
