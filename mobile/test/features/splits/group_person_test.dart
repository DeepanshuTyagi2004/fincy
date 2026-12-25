import 'dart:async';

import 'package:fincy/app/local_data.dart' show dataOwnerKeyName;
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';

import '../../support/amount_field.dart';
import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/settle_steps.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  group('group screen', () {
    shellTest('shows net, members with balances and expenses', (tester) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Flat 302'), findsWidgets);
      expect(find.text('You get back ₹1,620'), findsOneWidget);
      expect(find.text('BESCOM electricity'), findsOneWidget);
      expect(find.text('You paid'), findsOneWidget);
      await openBalances(tester);
      expect(find.text('Rohan Mehta'), findsOneWidget);
      expect(find.text('+₹1,240', findRichText: true), findsOneWidget);
    });

    shellTest('history names a member who left, and Someone for a deleted '
        'account; balances keep their paise (#87)', (tester) async {
      const goneId = '00000000-0000-4000-8000-0000000000b7';
      const deletedId = '00000000-0000-4000-8000-0000000000b8';
      final detail = groupDetail(
        expenses: [
          expense(id: 'e1', note: 'Gas', payer: goneId),
          expense(id: 'e2', note: 'Water', payer: deletedId),
          {
            ...expense(id: 'e3', note: 'Milk', paise: 6667),
            'shares': [
              {'userId': meId, 'paise': 3334},
              {'userId': rohanId, 'paise': 3333},
            ],
          },
        ],
      );
      detail['formerMembers'] = [
        {'userId': goneId, 'name': 'Neha Iyer', 'orbHue': 'rose'},
      ];
      detail['balances'] = [
        balance(rohanId, 'Rohan Mehta', 124033),
        balance(priyaId, 'Priya Nair', 38000),
      ];
      await openSplits(
        tester,
        splitsApi(detail: detail)..on(
          'GET',
          '/v1/splits/e1',
          (_) => FakeReply(200, {
            ...expense(id: 'e1', note: 'Gas', payer: goneId),
            'occurredOn': '2026-12-05',
          }),
        ),
        location: '/group/$flatId',
      );
      expect(find.text('You get back ₹1,620.33'), findsOneWidget);
      await openBalances(tester);
      expect(find.text('+₹1,240.33', findRichText: true), findsOneWidget);
      await closeSheet(tester);
      expect(find.text('you lent ₹33.33'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Water'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Neha Iyer paid'), findsOneWidget);
      expect(find.text('Someone paid'), findsOneWidget);
      // The split and its edit form name them too.
      await tester.tap(find.text('Gas'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Paid by Neha Iyer'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('detail-edit')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Neha Iyer'), findsWidgets);
    });

    // A deleted account keeps its balance but has no name and no member tile.
    shellTest('a deleted member who owes can still be settled with', (
      tester,
    ) async {
      final detail = groupDetail();
      (detail['members']! as List).removeAt(1);
      (detail['balances']! as List)[0] = balance(rohanId, '', 124000);
      final api = splitsApi(
        detail: detail,
      )..on('POST', '/v1/settlements', (_) => FakeReply(201, settlementJson()));
      await openSplits(tester, api, location: '/group/$flatId');
      await tester.tap(find.byKey(const ValueKey('group-settle')));
      await tester.pumpAndSettle();
      expect(find.text('Someone'), findsOneWidget);
      await tester.tap(find.text('Someone'));
      await tester.pumpAndSettle();
      expect(find.text('Someone paid you'), findsOneWidget);
      expect(
        find.text('Someone owes ₹1,240. This settles it.'),
        findsOneWidget,
      );
      await settleCash(tester);
      final sent = api.requests.singleWhere((r) => r.method == 'POST');
      expect((sent.body! as Map)['groupId'], flatId);
    });

    shellTest('the Overview names a deleted account Someone', (tester) async {
      await openSplits(
        tester,
        splitsApi(balances: [balance(rohanId, '', 124000)]),
      );
      await openOverview(tester);
      expect(balanceRow('Someone owes you ₹1,240'), findsOneWidget);
    });

    shellTest('balances list who left or deleted the account and still owes', (
      tester,
    ) async {
      const goneId = '00000000-0000-4000-8000-0000000000b7';
      final detail = groupDetail();
      detail['balances'] = [
        balance(rohanId, 'Rohan Mehta', 124000),
        balance(goneId, 'Neha Iyer', 38000),
        balance('00000000-0000-4000-8000-0000000000b8', '', -5000),
      ];
      detail['pendingInvites'] = [
        {'inviteId': 'i1', 'userId': goneId, 'name': 'Neha Iyer'},
      ];
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      await openBalances(tester);
      expect(find.text('Neha Iyer'), findsOneWidget);
      expect(find.text('+₹380', findRichText: true), findsOneWidget);
      expect(find.text('Someone'), findsOneWidget);
      await tester.tap(find.text('Neha Iyer'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
    });

    shellTest('a failed settle-up load is said, and can be read again', (
      tester,
    ) async {
      var down = true;
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/settlements',
          (_) => down
              ? const FakeReply(500, {})
              : const FakeReply(200, {
                  'items': <Object?>[],
                  'nextBefore': null,
                }),
        );
      await openSplits(tester, api, location: '/group/$flatId');
      final retry = find.byKey(const ValueKey('group-history-retry'));
      expect(find.text('Could not load the history.'), findsOneWidget);
      down = false;
      await tester.ensureVisible(retry);
      await tester.pumpAndSettle();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(retry, findsNothing);
    });

    shellTest('lists the user as You, then members, then who is invited', (
      tester,
    ) async {
      final detail = groupDetail()
        ..['pendingInvites'] = [
          {
            'inviteId': 'i1',
            'userId': '00000000-0000-4000-8000-0000000000aa',
            'name': 'Kabir Shah',
          },
        ];
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      await openBalances(tester);
      expect(find.text('You'), findsOneWidget);
      // The members are an orb grid: reading order is top to bottom, then
      // left to right.
      bool after(String a, String b) {
        final x = tester.getTopLeft(find.text(a));
        final y = tester.getTopLeft(find.text(b));
        return x.dy > y.dy || (x.dy == y.dy && x.dx > y.dx);
      }

      expect(after('Rohan Mehta', 'You'), isTrue);
      expect(find.text('Kabir Shah'), findsOneWidget);
      expect(find.text('Invited, waiting'), findsOneWidget);
      expect(after('Kabir Shah', 'Priya Nair'), isTrue);
    });

    shellTest('a group with only the user still lists the user', (
      tester,
    ) async {
      final detail = groupDetail()
        ..['members'] = [
          {'userId': meId, 'name': 'Aarav', 'orbHue': 'violet'},
        ]
        ..['balances'] = <Object?>[]
        ..['expenses'] = <Object?>[];
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      expect(find.text('Everyone is settled up'), findsOneWidget);
      await openBalances(tester);
      expect(find.text('You'), findsOneWidget);
    });

    shellTest('names the payer, a fallback title, owe and settled states', (
      tester,
    ) async {
      final detail = groupDetail(
        expenses: [
          expense(payer: rohanId, note: null),
          expense(id: 'e2', payer: '00000000-0000-4000-8000-0000000000ff'),
        ],
      );
      (detail['balances']! as List).clear();
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      expect(find.text('Shared expense'), findsOneWidget);
      expect(find.text('Rohan Mehta paid'), findsOneWidget);
      expect(find.text('Everyone is settled up'), findsOneWidget);
      await openBalances(tester);
      // Both members read settled up.
      expect(find.text('Settled up'), findsNWidgets(2));
    });

    shellTest('expense added by a non-participant shows Added by', (
      tester,
    ) async {
      final added = expense(payer: rohanId);
      added['createdBy'] = priyaId;
      (added['shares']! as List).removeWhere(
        (s) => (s! as Map)['userId'] == priyaId,
      );
      await openSplits(
        tester,
        splitsApi(detail: groupDetail(expenses: [added])),
        location: '/group/$flatId',
      );
      expect(
        find.text('Rohan Mehta paid · Added by Priya Nair'),
        findsOneWidget,
      );
    });

    shellTest('an expense the user added shows Added by you', (tester) async {
      final added = expense(payer: rohanId);
      added['createdBy'] = meId;
      (added['shares']! as List).removeWhere(
        (s) => (s! as Map)['userId'] == meId,
      );
      await openSplits(
        tester,
        splitsApi(detail: groupDetail(expenses: [added])),
        location: '/group/$flatId',
      );
      expect(find.text('Rohan Mehta paid · Added by you'), findsOneWidget);
    });

    shellTest('opening a group saves its members for the popup', (
      tester,
    ) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await SplitSnapshotStore(keys, meId).write(
        const SplitSnapshot(
          meId: meId,
          groups: [Group(id: flatId, name: 'Flat 302', memberCount: 3)],
          people: [],
          groupMembers: {},
        ),
      );
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        keys: keys,
      );
      final saved = (await SplitSnapshotStore(keys, meId).read())!;
      expect(
        saved.groupMembers[flatId]!.map((m) => m.name),
        contains('Priya Nair'),
      );
    });

    shellTest('lists the people not on Fincy that were put in the group', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      final store = PendingStore(keys, meId);
      final state = await store.read();
      await store.write(
        PendingState(
          members: state.members,
          entries: state.entries,
          groups: const {
            flatId: ['p-kabir'],
          },
        ),
      );
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        keys: keys,
      );
      await openBalances(tester);
      expect(find.text('Kabir Shah'), findsOneWidget);
      // Kabir owes 810: the figure shows, dimmed with a dashed ring.
      expect(find.text('+₹810'), findsOneWidget);
      await tester.ensureVisible(find.text('Kabir Shah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kabir Shah'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
    });

    shellTest('a group page that fails to page on offers a retry', (
      tester,
    ) async {
      final first = [
        for (var i = 0; i < 10; i++) expense(id: 'a$i', note: 'First $i'),
      ];
      final api =
          splitsApi(
            detail: groupDetail(expenses: first)..['nextBefore'] = 'cursor-1',
          )..reply('GET', '/v1/splits', [
            const FakeReply(500, {'error': 'boom'}),
            FakeReply(200, {
              'items': [expense(id: 'b1', note: 'Second page')],
              'nextBefore': null,
            }),
          ]);
      await openSplits(tester, api, location: '/group/$flatId');
      final gate = Completer<void>();
      api.gate = gate.future;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsNothing);
      expect(find.text('Second page'), findsOneWidget);
    });

    shellTest('an expense row shows the day spent, not the day added', (
      tester,
    ) async {
      final detail = groupDetail(
        expenses: [expense()..['occurredOn'] = '2026-11-30'],
      );
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      // The heading over the row says the day, so the row does not.
      expect(find.text('Monday, 30 November'), findsOneWidget);
      expect(find.text('You paid'), findsOneWidget);
    });

    shellTest('a group read again while paging on does not spin for ever', (
      tester,
    ) async {
      final first = [
        for (var i = 0; i < 10; i++) expense(id: 'a$i', note: 'First $i'),
      ];
      final api =
          splitsApi(
            detail: groupDetail(expenses: first)..['nextBefore'] = 'cursor-1',
          )..reply('GET', '/v1/splits', [
            FakeReply(200, {
              'items': [expense(id: 'b1', note: 'Second page')],
              'nextBefore': null,
            }),
          ]);
      await openSplits(tester, api, location: '/group/$flatId');
      final gate = Completer<void>();
      api.gate = gate.future;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      api.gate = null;
      ProviderScope.containerOf(
        tester.element(find.byType(GroupPage)),
      ).invalidate(groupDetailProvider(flatId));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    shellTest('shows owing and an empty expense list', (tester) async {
      final detail = groupDetail(expenses: []);
      (detail['balances']! as List)
        ..clear()
        ..add(balance(rohanId, 'Rohan Mehta', -5000));
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      expect(find.text('You owe ₹50'), findsOneWidget);
      expect(find.text('No expenses in this group yet.'), findsOneWidget);
    });

    shellTest('opens a member with the group, and starts a group split', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      await openBalances(tester);
      await tester.tap(find.text('Rohan Mehta'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsOneWidget);
      expect(
        tester.widget<SettlePage>(find.byType(SettlePage)).groupId,
        flatId,
      );
    });

    shellTest('Add a split opens the new split with this group', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      await tester.scrollUntilVisible(
        find.text('Add a split'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Add a split'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SplitForm>(find.byType(SplitForm)).args.groupId,
        flatId,
      );
    });

    shellTest('expense rows say what the split means for the user', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(
          detail: groupDetail(
            expenses: [
              expense(),
              expense(id: 'e2', payer: rohanId, note: 'Wi-Fi'),
            ],
          ),
        ),
        location: '/group/$flatId',
      );
      // They paid 3,240 and Rohan's half is theirs to get back; on the other,
      // their own half is their share.
      expect(find.text('you lent ₹1,620'), findsOneWidget);
      expect(find.text('you borrowed ₹1,620'), findsOneWidget);
      expect(find.text('₹3,240'), findsNWidgets(2));
    });

    shellTest('Settle up sits under the cover, Add a split at the foot', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      final split = tester.getRect(find.text('Add a split'));
      final settle = tester.getRect(find.text('Settle up'));
      expect(settle.bottom, lessThan(split.top));
      expect(split.bottom, lessThanOrEqualTo(844));
    });

    shellTest('Settle up asks who when several owe, then opens that one', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      await tester.tap(find.byKey(const ValueKey('group-settle')));
      await tester.pumpAndSettle();
      expect(find.text('Settle up with'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settle-$priyaId')));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsOneWidget);
      final page = tester.widget<SettlePage>(find.byType(SettlePage));
      expect(page.id, priyaId);
      expect(page.groupId, flatId);
    });

    shellTest('Settle up goes straight to the one person who owes', (
      tester,
    ) async {
      final detail = groupDetail();
      (detail['balances']! as List).removeLast();
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      await tester.tap(find.byKey(const ValueKey('group-settle')));
      await tester.pumpAndSettle();
      expect(find.text('Settle up with'), findsNothing);
      expect(find.byType(SettlePage), findsOneWidget);
    });

    shellTest('Settle up can be closed without a pick, and is off when even', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      await tester.tap(find.byKey(const ValueKey('group-settle')));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsNothing);
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('Settle up is off when nobody owes anything', (tester) async {
      final detail = groupDetail();
      (detail['balances']! as List).clear();
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
      );
      expect(
        tester
            .widget<FincyButton>(find.byKey(const ValueKey('group-settle')))
            .onPressed,
        isNull,
      );
    });

    shellTest('a person not on Fincy, settled, says so in the member grid', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: 0);
      final store = PendingStore(keys, meId);
      final state = await store.read();
      await store.write(
        PendingState(
          members: state.members,
          entries: state.entries,
          groups: const {
            flatId: ['p-kabir'],
          },
        ),
      );
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        keys: keys,
      );
      await openBalances(tester);
      expect(find.text('Not on Fincy yet'), findsOneWidget);
    });

    shellTest('Settle up with a person not on Fincy opens their settle', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      final store = PendingStore(keys, meId);
      final state = await store.read();
      await store.write(
        PendingState(
          members: state.members,
          entries: state.entries,
          groups: const {
            flatId: ['p-kabir'],
          },
        ),
      );
      final detail = groupDetail();
      (detail['balances']! as List).clear();
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/group/$flatId',
        keys: keys,
      );
      await tester.tap(find.byKey(const ValueKey('group-settle')));
      await tester.pumpAndSettle();
      final page = tester.widget<SettlePage>(find.byType(SettlePage));
      expect(page.id, 'p-kabir');
      expect(page.groupId, isNull);
    });

    shellTest('shows the error state and retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/groups/$flatId', [
          const FakeReply(500, {'error': 'x'}),
          FakeReply(200, groupDetail()),
        ]);
      await openSplits(tester, api, location: '/group/$flatId');
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      await openBalances(tester);
      expect(find.text('Rohan Mehta'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('person screen', () {
    shellTest('Split from a person\'s page starts with them picked', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      await tester.tap(find.byKey(const ValueKey('person-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('person-split')));
      await tester.pumpAndSettle();
      final args = tester.widget<SplitForm>(find.byType(SplitForm)).args;
      expect(args.personId, rohanId);
      // Past the payment step, Who has them in already.
      await tester.tap(find.byKey(const ValueKey('split-pay-mode-1')));
      await tester.pumpAndSettle();
      await typeAmount(tester, '90');
      await tapPastPad(tester, find.text('Next'));
      expect(
        tester
            .widget<PersonGridTile>(
              find.widgetWithText(PersonGridTile, 'Rohan Mehta'),
            )
            .selected,
        isTrue,
      );
    });

    shellTest('shows who owes what and opens settle', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      // The name is on the card, and the line names who owes whom.
      expect(find.text('Rohan Mehta'), findsOneWidget);
      expect(find.text('Rohan Mehta owes you'), findsOneWidget);
      // The card says it, and no row under it repeats it.
      expect(balanceRow('Rohan Mehta owes you ₹1,240'), findsOneWidget);
      expect(find.text('₹1,240'), findsOneWidget);
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsOneWidget);
    });

    shellTest('shows what the user owes', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$priyaId');
      expect(find.text('You owe Priya Nair'), findsOneWidget);
      expect(balanceRow('You owe Priya Nair ₹350'), findsOneWidget);
      expect(find.text('₹350'), findsOneWidget);
    });

    FakeApi settledApi({
      List<Object?>? people,
      List<Object?> splits = const [],
      List<Object?> settlements = const [],
    }) => splitsApi(balances: [], people: people ?? [])
      ..on(
        'GET',
        '/v1/splits',
        (_) => FakeReply(200, {'items': splits, 'nextBefore': null}),
      )
      ..on(
        'GET',
        '/v1/settlements',
        (_) => FakeReply(200, {'items': settlements, 'nextBefore': null}),
      );

    shellTest('a person you share nothing with is not found', (tester) async {
      await openSplits(tester, settledApi(), location: '/person/$rohanId');
      expect(find.text('Not found'), findsOneWidget);
    });

    shellTest('a settled person shows the history and no settle action', (
      tester,
    ) async {
      final api = settledApi(
        people: [
          {'userId': rohanId, 'name': 'Rohan Mehta', 'orbHue': 'cyan'},
        ],
        splits: [expense(id: 'a1', note: 'Groceries')],
      );
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('You are settled up with Rohan Mehta.'), findsOneWidget);
      expect(find.text('Groceries'), findsOneWidget);
      expect(find.text('Settle up'), findsNothing);
    });

    shellTest('a settled group member opens from the group', (tester) async {
      final detail = groupDetail();
      (detail['balances']! as List).clear();
      final api = settledApi()
        ..on('GET', '/v1/groups/$flatId', (_) => FakeReply(200, detail));
      await openSplits(tester, api, location: '/person/$rohanId?group=$flatId');
      expect(
        find.text('You are settled up with Rohan Mehta in this group.'),
        findsOneWidget,
      );
      expect(find.text('Settle up'), findsNothing);
    });

    // Someone who left, disconnected or deleted their account is in no list.
    for (final (what, splits, settlements) in [
      ('a split', [expense(id: 'a1')], <Object?>[]),
      ('a settle-up', <Object?>[], [settlementJson()]),
    ]) {
      shellTest('$what alone is shared history: the page opens', (
        tester,
      ) async {
        final api = settledApi(splits: splits, settlements: settlements);
        await openSplits(tester, api, location: '/person/$rohanId');
        expect(find.text('You are settled up with Someone.'), findsOneWidget);
        expect(find.text('Splits with Someone'), findsOneWidget);
        expect(find.text('Settle up'), findsNothing);
      });
    }

    shellTest('a Fincy person lists the splits with them and pages on scroll', (
      tester,
    ) async {
      final api = splitsApi()
        ..on('GET', '/v1/splits', (r) {
          return FakeReply(200, {
            'items': [
              for (var i = 0; i < 12; i++)
                expense(id: 'a$i', note: 'With Rohan $i'),
            ],
            'nextBefore': 'cursor-1',
          });
        })
        ..on('GET', '/v1/splits/a0', (_) => FakeReply(200, expense(id: 'a0')));
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('Splits with Rohan Mehta'), findsOneWidget);
      expect(find.text('With Rohan 0'), findsOneWidget);
      await tester.tap(find.text('With Rohan 0'));
      await tester.pumpAndSettle();
      expect(api.count('GET', '/v1/splits/a0'), 1);
    });

    shellTest('split rows carry the group tag and what it did between you', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits',
          (_) => FakeReply(200, {
            'items': [
              expense(id: 'a1', note: 'Groceries'),
              {
                ...expense(id: 'a2', payer: rohanId, note: 'Swiggy'),
                'groupId': null,
              },
              expense(id: 'a3', payer: priyaId, note: 'Cab'),
            ],
            'nextBefore': null,
          }),
        );
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('Splits with Rohan Mehta'), findsOneWidget);
      expect(find.textContaining('Flat 302 · 5 Dec 2026'), findsNWidgets(2));
      expect(find.textContaining('Just you two · 5 Dec 2026'), findsOneWidget);
      // The user paid: Rohan owes his half. Rohan paid: the user owes theirs.
      expect(find.text('+₹1,620', findRichText: true), findsWidgets);
      expect(find.text('You lent'), findsOneWidget);
      expect(find.text('−₹1,620', findRichText: true), findsOneWidget);
      expect(find.text('You borrowed'), findsOneWidget);
      // A third person paid: no net between the two, the total shows.
      expect(find.text('₹3,240'), findsOneWidget);
    });

    shellTest('a split in a group the list does not know has no tag', (
      tester,
    ) async {
      final api = splitsApi(groups: const [])
        ..on(
          'GET',
          '/v1/splits',
          (_) => FakeReply(200, {
            'items': [expense(id: 'a1', note: 'Groceries')],
            'nextBefore': null,
          }),
        );
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('5 Dec 2026'), findsOneWidget);
    });

    shellTest('a Fincy person pages on, shows loading, fails and retries', (
      tester,
    ) async {
      final api = splitsApi()
        ..reply('GET', '/v1/splits', [
          FakeReply(200, {
            'items': [
              for (var i = 0; i < 12; i++)
                expense(id: 'a$i', note: 'With Rohan $i'),
            ],
            'nextBefore': 'cursor-1',
          }),
          const FakeReply(500, {'error': 'boom'}),
          FakeReply(200, {
            'items': [expense(id: 'b1', note: 'Page two')],
            'nextBefore': null,
          }),
        ]);
      await openSplits(tester, api, location: '/person/$rohanId');
      final gate = Completer<void>();
      api.gate = gate.future;
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Try again'), findsOneWidget);
      await tester.ensureVisible(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Try again'), findsNothing);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Page two'), findsOneWidget);
      expect(api.count('GET', '/v1/splits'), 3);
    });

    shellTest('a Fincy person with no splits shows no splits section', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/splits',
          (_) =>
              const FakeReply(200, {'items': <Object?>[], 'nextBefore': null}),
        );
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(api.count('GET', '/v1/splits'), 1);
      expect(find.text('Splits with Rohan Mehta'), findsNothing);
    });

    shellTest('a pending person shows phone and local history', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: await keysWithKabir(),
      );
      expect(find.text('Kabir Shah'), findsOneWidget);
      expect(find.text('Not on Fincy yet · +919811111111'), findsOneWidget);
      // Phone line only: the amount is not said in words too.
      expect(balanceRow('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('BESCOM electricity'), findsOneWidget);
    });

    shellTest('a person not on Fincy can be invited from their page', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: await keysWithKabir(),
      );
      await tester.tap(find.byKey(const ValueKey('person-invite')));
      await tester.pumpAndSettle();
      expect(find.text('Invite to Fincy'), findsWidgets);
      expect(find.textContaining('Hi Kabir Shah!'), findsOneWidget);
    });

    shellTest('a person on Fincy has no invite action', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      expect(find.byKey(const ValueKey('person-invite')), findsNothing);
    });

    shellTest('settled pending person has no history and says so', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: await keysWithKabir(owes: 0),
      );
      expect(find.text('You are settled up with Kabir Shah.'), findsOneWidget);
      expect(find.text('History'), findsNothing);
      expect(find.text('Settled up'), findsOneWidget);
      expect(find.text('Settle up'), findsNothing);
    });

    shellTest('from a group the person shows that group balance', (
      tester,
    ) async {
      // Global net with Rohan is +1,240; in this group it is -500.
      final detail = groupDetail();
      (detail['balances']! as List)
        ..clear()
        ..add(balance(rohanId, 'Rohan Mehta', -50000));
      await openSplits(
        tester,
        splitsApi(detail: detail),
        location: '/person/$rohanId?group=$flatId',
      );
      expect(find.text('₹500'), findsOneWidget);
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(settleAmount(tester), contains('500'));
    });

    shellTest('a group balance with zero global net is not "not found"', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(balances: []),
        location: '/person/$rohanId?group=$flatId',
      );
      expect(find.text('Not found'), findsNothing);
      expect(find.text('₹1,240'), findsOneWidget);
    });

    shellTest('an unknown pending person is not found', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/p-nobody');
      expect(find.text('Not found'), findsOneWidget);
    });

    shellTest('shows the error state and retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/balances', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, [
            {
              'userId': rohanId,
              'name': 'Rohan Mehta',
              'orbHue': 'cyan',
              'netPaise': 100,
            },
          ]),
        ]);
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Rohan Mehta'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: await keysWithKabir(),
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      expect(find.byType(ErrorState), findsNothing);
    });
  });

  group('settled, cancelled out or unreadable', () {
    Map<String, Object?> detail(List<Object?> balances) =>
        groupDetail()..['balances'] = balances;

    shellTest('a recorded settle-up with a phone-only person is not an '
        'expense', (tester) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: keys,
      );
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record a payment I received'));
      await tester.pumpAndSettle();
      expect(find.text('Settle-up'), findsOneWidget);
      final saved = await PendingStore(keys, meId).read();
      expect(saved.entries.map((e) => e.settlement), [false, true]);
    });

    shellTest('a group whose debts cancel out is not Settled up', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(
          detail: detail([
            balance(rohanId, 'Rohan Mehta', 500),
            balance(priyaId, 'Priya Nair', -500),
          ]),
        ),
        location: '/group/$flatId',
      );
      expect(find.text('Balances cancel out'), findsOneWidget);
    });

    // Their balance is not per group: it would count in each group they are in.
    shellTest('people on this phone stay out of the group sums', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: 500);
      await PendingStore(keys, meId).write(
        PendingState(
          members: (await PendingStore(keys, meId).read()).members,
          entries: (await PendingStore(keys, meId).read()).entries,
          groups: const {
            flatId: ['p-kabir'],
          },
        ),
      );
      await openSplits(
        tester,
        splitsApi(detail: detail([]), breakdown: []),
        keys: keys,
      );
      expect(find.text('You get back ₹5'), findsNothing);
      await tester.tap(find.text('Flat 302'));
      await tester.pumpAndSettle();
      expect(find.textContaining('You get back'), findsNothing);
      expect(find.text('Everyone is settled up'), findsOneWidget);
    });

    shellTest('a group row with debts both ways reads cancel out', (
      tester,
    ) async {
      Map<String, Object?> part(int net) => {
        'groupId': flatId,
        'groupName': 'Flat 302',
        'netPaise': net,
      };
      await openSplits(
        tester,
        splitsApi(
          breakdown: [
            balance(rohanId, 'Rohan Mehta', 500)..['parts'] = [part(500)],
            balance(priyaId, 'Priya Nair', -500)..['parts'] = [part(-500)],
          ],
        ),
      );
      expect(find.text('Balances cancel out'), findsOneWidget);
      expect(find.text('Settled'), findsNothing);
    });

    shellTest('someone with nothing owed either way reads settled up', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(breakdown: [balance(rohanId, 'Rohan Mehta', 0)]),
      );
      await openOverview(tester);
      expect(
        balanceRow('You are settled up with Rohan Mehta.'),
        findsOneWidget,
      );
    });

    shellTest('settling from a group says settled in this group', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(detail: detail([])),
        location: '/settle/$rohanId?group=$flatId',
      );
      expect(
        find.text('You are settled up with Rohan Mehta in this group.'),
        findsOneWidget,
      );
    });

    shellTest('a split with paise is not rounded in the list', (tester) async {
      final group = groupDetail(expenses: [expense(paise: 9950)]);
      await openSplits(
        tester,
        splitsApi(detail: group),
        location: '/group/$flatId',
      );
      // The row, and the day's total over it.
      expect(find.text('₹99.50'), findsNWidgets(2));
    });

    shellTest('a group that is gone says so, in the settings too', (
      tester,
    ) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/groups/$flatId',
          (_) => const FakeReply(404, {'error': 'not_found'}),
        );
      await openSplits(tester, api, location: '/group/$flatId');
      expect(find.text('Not found'), findsOneWidget);
      expect(find.textContaining('Check your connection'), findsNothing);
    });

    shellTest('a group read offline says so', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/group/$flatId',
        offline: true,
      );
      expect(find.byType(OfflineState), findsOneWidget);
    });

    shellTest('a failed history read says so and retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/splits', [
          const FakeReply(500, {'error': 'x'}),
          FakeReply(200, {
            'items': [expense(id: 'a1', note: 'Groceries')],
            'nextBefore': null,
          }),
        ]);
      await openSplits(tester, api, location: '/person/$rohanId');
      expect(find.text('Could not load the history.'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('person-history-retry')));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsOneWidget);
    });
  });
}

/// Opens the group's Balances sheet: every member and what they owe.
Future<void> openBalances(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const ValueKey('group-balances')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('group-balances')));
  await tester.pumpAndSettle();
}

Future<void> closeSheet(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}
