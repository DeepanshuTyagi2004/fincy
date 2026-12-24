import 'package:fincy/features/splits/contact_picker.dart';
import 'dart:async';
import 'dart:convert';

import 'package:fincy/app/local_data.dart';
import 'package:fincy/features/splits/countdown_page.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/person_view.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/amount_field.dart';
import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

/// A key store whose owner record cannot be read.
class _NoOwnerKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) => name == dataOwnerKeyName
      ? Future.error(StateError('locked'))
      : super.read(name);
}

Finder _group(String name) => find.ancestor(
  of: find.text(name),
  matching: find.byWidgetPredicate(
    (w) => w is FincyCard && '${w.key}'.contains('split-group-'),
  ),
);

Finder _chip(String name) => find.widgetWithText(FincyChip, name);

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

void main() {
  group('device balances offline', () {
    shellTest('the Splits tab keeps device balances and says the rest is '
        'offline, with no combined total', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        keys: await keysWithKabir(),
        offline: true,
      );
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(
        find.text('The list below has only people not on Fincy yet.'),
        findsOneWidget,
      );
      expect(find.byType(OfflineState), findsOneWidget);
      // The server's parts are not drawn.
      expect(find.text('Groups'), findsNothing);
      expect(find.text('New group'), findsNothing);
    });

    shellTest('the Splits tab with nothing on the device shows only the '
        'offline state', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        keys: MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits,
        offline: true,
      );
      expect(find.byType(OfflineState), findsOneWidget);
      expect(find.text('Owed to you'), findsNothing);
    });

    shellTest('while the server answers, device balances show with a note', (
      tester,
    ) async {
      final api = splitsApi();
      final release = Completer<void>();
      api.gate = release.future;
      await openSplits(tester, api, keys: await keysWithKabir());
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(find.text('Loading your splits'), findsOneWidget);
      expect(find.byType(LoadingState), findsNothing);
      release.complete();
      await tester.pumpAndSettle();
      expect(find.text('Flat 302'), findsOneWidget);
      expect(find.text('Loading your splits'), findsNothing);
    });

    shellTest('the owner comes from the key store: /v1/me failing does not '
        'hide device balances', (tester) async {
      final api = splitsApi()
        ..on('GET', '/v1/me', (_) => const FakeReply(500, {}));
      await openSplits(tester, api, keys: await keysWithKabir());
      expect(find.text('Flat 302'), findsOneWidget);
      await openOverview(tester);
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
    });

    shellTest('a phone with no saved owner asks /v1/me and saves it', (
      tester,
    ) async {
      final api = splitsApi();
      final keys = await keysWithKabir();
      keys.values.remove(dataOwnerKeyName);
      await openSplits(tester, api, keys: keys);
      expect(find.text('Flat 302'), findsOneWidget);
      await openOverview(tester);
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(String.fromCharCodes(keys.values[dataOwnerKeyName]!), meId);
    });

    shellTest('an unreadable owner shows an error with retry', (tester) async {
      await openSplits(tester, splitsApi(), keys: _NoOwnerKeys());
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
    });

    shellTest('an unreadable owner shows an error on the new split', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        keys: _NoOwnerKeys(),
        location: '/split/new',
      );
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(ErrorState), findsOneWidget);
    });

    shellTest('a pending person opens and settles with the network off', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        splitsApi(),
        keys: keys,
        location: '/person/p-kabir',
        offline: true,
      );
      expect(find.byType(PersonPage), findsOneWidget);
      expect(find.text('Kabir Shah'), findsOneWidget);
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      final entries = (saved as Map)['entries']! as List;
      expect(entries.map((e) => (e as Map)['paise']), [81000, -81000]);
    });

    shellTest('a server person offline shows the offline state', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/$rohanId',
        offline: true,
      );
      expect(find.byType(OfflineState), findsOneWidget);
    });

    shellTest('a refresh keeps the settle form, which takes the new net', (
      tester,
    ) async {
      final api = splitsApi();
      await openSplits(tester, api, location: '/settle/$rohanId');
      expect(settleAmount(tester), contains('1,240'));
      api.on(
        'GET',
        '/v1/balances',
        (_) => FakeReply(200, [balance(rohanId, 'Rohan Mehta', 50000)]),
      );
      _container(tester).invalidate(balancesProvider);
      await tester.pump();
      expect(find.byType(LoadingState), findsNothing);
      await tester.pumpAndSettle();
      // Nothing was typed: the fresh amount is the one offered.
      expect(settleAmount(tester), '₹500');
      expect(find.textContaining('The balance changed'), findsOneWidget);
    });

    shellTest('the person page shows loading while it refreshes', (
      tester,
    ) async {
      final api = splitsApi();
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('₹1,240'), findsOneWidget);
      api.gate = Completer<void>().future;
      _container(
        tester,
      ).invalidate(personViewProvider((id: rohanId, groupId: null)));
      _container(tester).invalidate(balancesProvider);
      await tester.pump();
      await tester.pump();
      expect(find.byType(LoadingState), findsOneWidget);
      expect(find.text('₹1,240'), findsNothing);
    });
  });

  group('new split offline', () {
    shellTest('a split with a person not on Fincy is blocked offline too', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: 0);
      final api = splitsApi();
      await openSplits(
        tester,
        api,
        keys: keys,
        location: '/split/new',
        offline: true,
      );
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(find.byType(OfflineState), findsOneWidget);
      // Server people and groups are not offered.
      expect(find.text('Rohan Mehta'), findsNothing);
      expect(find.text('Flat 302'), findsNothing);
      await typeAmount(tester, '600');
      await tester.pumpAndSettle();
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, find.text('Save split'));
      expect(find.byType(CountdownPage), findsNothing);
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect((saved as Map)['entries'], isEmpty);
      expect(api.requests.where((r) => r.method == 'POST'), isEmpty);
    });
    shellTest('adding a person offline says the number could not be checked', (
      tester,
    ) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await openSplits(
        tester,
        splitsApi(),
        keys: keys,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(() async => null)],
        offline: true,
      );
      await _tap(tester, find.byKey(const ValueKey('split-contacts')));
      await _tap(tester, find.text('Type a number'));
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Kabir');
      await tester.enterText(
        find.widgetWithText(TextField, 'Phone number'),
        '9811111111',
      );
      await _tap(tester, find.text('Check number'));
      expect(
        find.text('Could not check that number. Try again.'),
        findsOneWidget,
      );
      expect(keys.values['pending_people_$meId'], isNull);
    });
    shellTest('a group split retries the group after a failed read', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('GET', '/v1/groups/$flatId', [
          const FakeReply(500, {}),
          FakeReply(200, groupDetail()),
        ]);
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, _group('Flat 302'));
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(UnreachableState), findsNothing);
      expect(find.text('Save split'), findsOneWidget);
    });

    shellTest('the Splits tab retries the server part beside device '
        'balances', (tester) async {
      var down = true;
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/balances',
          (_) => down
              ? const FakeReply(500, {'error': 'x'})
              : const FakeReply(200, []),
        );
      await openSplits(tester, api, keys: await keysWithKabir());
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(find.byType(UnreachableState), findsOneWidget);
      down = false;
      await _tap(tester, find.text('Try again'));
      expect(find.byType(UnreachableState), findsNothing);
      await openOverview(tester);
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
    });

    shellTest('a group split needs the group: its failure shows the state '
        'alone', (tester) async {
      final api = splitsApi()
        ..on('GET', '/v1/groups/$flatId', (_) => const FakeReply(500, {}));
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, _group('Flat 302'));
      expect(find.byType(UnreachableState), findsOneWidget);
      expect(find.text('Save split'), findsNothing);
    });
  });
}
