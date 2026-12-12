import 'dart:async';

import 'package:fincy/app/local_data.dart' show dataOwnerKeyName;
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/settle_page.dart';
import 'package:fincy/widgets/orb.dart';
import 'package:fincy/widgets/rings.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  group('group screen', () {
    shellTest('shows net, members with balances and expenses', (tester) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Flat 302'), findsWidgets);
      expect(find.text('You get back'), findsOneWidget);
      expect(find.text('+₹1,620', findRichText: true), findsOneWidget);
      expect(find.text('Rohan Mehta'), findsOneWidget);
      expect(find.text('+₹1,240', findRichText: true), findsWidgets);
      expect(find.text('BESCOM electricity'), findsOneWidget);
      expect(find.text('You paid · 5 Dec 2026'), findsOneWidget);
      // The group's avatar is the centre of the orbit, with no separate
      // "group · N people" line under it.
      expect(find.text('Flat 302 · 3 people'), findsNothing);
      expect(
        find.descendant(of: find.byType(Rings), matching: find.byType(Orb)),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: find.byType(Rings),
          matching: find.text('You get back'),
        ),
        findsOneWidget,
      );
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
      expect(find.text('You'), findsOneWidget);
      final you = tester.getTopLeft(find.text('You')).dy;
      expect(tester.getTopLeft(find.text('Rohan Mehta')).dy, greaterThan(you));
      expect(find.text('Kabir Shah'), findsOneWidget);
      expect(find.text('Invited, waiting'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Kabir Shah')).dy,
        greaterThan(tester.getTopLeft(find.text('Priya Nair')).dy),
      );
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
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Settled up'), findsOneWidget);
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
      expect(find.text('Rohan Mehta paid · 5 Dec 2026'), findsOneWidget);
      // The caption and the two settled-up balances all use one string.
      expect(find.text('Settled up'), findsNWidgets(3));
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
        find.text('Rohan Mehta paid · 5 Dec 2026 · Added by Priya Nair'),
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
      expect(
        find.text('Rohan Mehta paid · 5 Dec 2026 · Added by you'),
        findsOneWidget,
      );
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
      expect(find.text('Kabir Shah'), findsOneWidget);
      expect(find.text('Not on Fincy yet'), findsOneWidget);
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
      expect(find.text('You owe'), findsWidgets);
      expect(find.text('No expenses in this group yet.'), findsOneWidget);
    });

    shellTest('opens a member with the group, and starts a group split', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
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

    shellTest('Split a bill opens the new split with this group', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/group/$flatId');
      await tester.scrollUntilVisible(
        find.text('Split a bill'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Split a bill'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
      expect(find.text('Rohan Mehta'), findsWidgets);
    });

    shellTest('shows the error state and retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/groups/$flatId', [
          const FakeReply(500, {'error': 'x'}),
          FakeReply(200, groupDetail()),
        ]);
      await openSplits(tester, api, location: '/group/$flatId');
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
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
    shellTest('shows who owes what and opens settle', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      expect(find.text('Rohan Mehta'), findsOneWidget);
      // The amount is in the orbit pill and the big figure, not a third time.
      expect(find.text('Rohan Mehta owes you ₹1,240'), findsNothing);
      expect(find.text('+₹1,240', findRichText: true), findsNWidgets(2));
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(find.byType(SettlePage), findsOneWidget);
    });

    shellTest('shows what the user owes', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$priyaId');
      expect(find.text('You owe Priya Nair ₹350'), findsNothing);
      expect(find.text('−₹350', findRichText: true), findsWidgets);
    });

    shellTest('a person with no balance is not found', (tester) async {
      await openSplits(
        tester,
        splitsApi(balances: []),
        location: '/person/$rohanId',
      );
      expect(find.text('Not found'), findsOneWidget);
    });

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
      expect(find.text('Splits'), findsOneWidget);
      expect(find.text('With Rohan 0'), findsOneWidget);
      await tester.tap(find.text('With Rohan 0'));
      await tester.pumpAndSettle();
      expect(api.count('GET', '/v1/splits/a0'), 1);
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
      expect(find.text('Splits'), findsNothing);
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
      expect(find.text('Kabir Shah owes you ₹810'), findsNothing);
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
      expect(find.text('−₹500', findRichText: true), findsWidgets);
      await tester.tap(find.text('Settle up'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '500'), findsOneWidget);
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
      expect(find.text('+₹1,240', findRichText: true), findsWidgets);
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
}
