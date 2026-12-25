import 'dart:convert';

import 'package:fincy/app/dealt.dart';
import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/features/splits/group_avatar.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/photo_picker.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderScope;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

FakeReply groupReply(String name) => FakeReply(200, {
  'id': 'g-new',
  'name': name,
  'members': [
    {'userId': meId, 'name': 'Me'},
  ],
  'expenses': <Object?>[],
  'balances': <Object?>[],
});

/// A backend where a posted group shows up in the next group list.
FakeApi _api({List<FakeReply>? posts, bool priya = false}) {
  final groups = <Object?>[];
  final api = splitsApi(
    balances: [
      balance(rohanId, 'Rohan Mehta', 100),
      if (priya) balance(priyaId, 'Priya Nair', -100, 'azure'),
    ],
  )..on('GET', '/v1/groups', (_) => FakeReply(200, groups));
  api.on('POST', '/v1/groups', (r) {
    if (posts != null && posts.isNotEmpty) {
      final reply = posts.removeAt(0);
      if (reply.status != 201) return reply;
    }
    final group = {
      'id': 'g-new',
      'name': (r.body! as Map)['name'],
      'createdAt': '2026-12-06T00:00:00.000Z',
      'memberCount': ((r.body! as Map)['memberUserIds']! as List).length + 1,
    };
    groups.add(group);
    return FakeReply(201, group);
  });
  // The page the created group opens on.
  api.on('GET', '/v1/groups/g-new', (_) {
    final g = groups.last! as Map;
    return FakeReply(200, {
      'id': 'g-new',
      'name': g['name'],
      'members': [
        {'userId': meId, 'name': 'Me'},
      ],
      'expenses': <Object?>[],
      'balances': <Object?>[],
    });
  });
  return api;
}

Finder _person(String name) => find.widgetWithText(PersonGridTile, name);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String value) async {
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pumpAndSettle();
}

void main() {
  group('new group', () {
    shellTest('the tab offers New group, and a created group is listed', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api);
      await _tap(tester, find.text('New group'));
      expect(find.byType(NewGroupPage), findsOneWidget);
      await _fill(tester, 'Group name', 'Goa trip');
      await _tap(tester, _person('Rohan Mehta'));
      await _tap(tester, find.text('Create and invite 1'));
      expect(api.requests.singleWhere((r) => r.method == 'POST').body, {
        'name': 'Goa trip',
        'memberUserIds': [rohanId],
        'clientId': anything,
      });
      // The new group's page opens; back goes to the tab, with the group in
      // the list (read again).
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Goa trip'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(find.text('Goa trip'), findsOneWidget);
      expect(find.text('2 people'), findsOneWidget);
    });

    shellTest('the colour shown is the colour the group keeps', (tester) async {
      await openSplits(tester, _api(), location: '/groups/new');
      Dealt shown() => tester.widget<GroupArt>(find.byType(GroupArt)).dealt!;
      final first = shown();
      await _tap(tester, find.byKey(const ValueKey('new-group-colour')));
      final picked = shown();
      expect(picked.pigment, isNot(first.pigment));
      await _fill(tester, 'Group name', 'Goa trip');
      await _tap(tester, find.text('Create group'));
      final kept = ProviderScope.containerOf(
        tester.element(find.byType(GroupPage)),
      ).read(dealDeckProvider).value!.peek('group:g-new')!;
      expect(kept.pigment, picked.pigment);
    });

    shellTest('a group of only the user is allowed', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/groups/new');
      expect(find.textContaining('Only you for now'), findsNothing);
      await _fill(tester, 'Group name', 'Solo');
      await _tap(tester, find.text('Create group'));
      expect(
        (api.requests.singleWhere((r) => r.method == 'POST').body!
            as Map)['memberUserIds'],
        isEmpty,
      );
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Solo'), findsOneWidget);
    });

    shellTest('people not on Fincy join on this device only', (tester) async {
      final api = _api()
        ..on(
          'POST',
          '/v1/people/lookup',
          (_) => const FakeReply(200, {'onFincy': false}),
        );
      final keys = await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: [
          contactPickerProvider.overrideWithValue(
            () async => const PickedContact(
              name: 'Kabir Shah',
              numbers: ['+91 98111 11111'],
            ),
          ),
        ],
      );
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, find.text('Contacts'));
      // The invite message opens; close it.
      expect(find.text('Invite to Fincy'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(
        tester.widget<PersonGridTile>(_person('Kabir Shah')).selected,
        isTrue,
      );
      await _tap(tester, find.text('Create group'));
      final body = api.requests
          .singleWhere((r) => r.path == '/v1/groups' && r.method == 'POST')
          .body!;
      expect((body as Map)['memberUserIds'], isEmpty);
      expect(jsonEncode(body), isNot(contains('Kabir')));
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      final groups = (saved as Map)['groups']! as Map;
      expect(groups['g-new'], hasLength(1));
    });

    shellTest('new group members become invites', (tester) async {
      const aditi = '00000000-0000-4000-8000-0000000000d4';
      final api = _api()
        ..on(
          'POST',
          '/v1/people/lookup',
          (_) => const FakeReply(200, {
            'onFincy': true,
            'userId': aditi,
            'name': 'Aditi Rao',
          }),
        )
        ..on(
          'POST',
          '/v1/groups/g-new/invites/users',
          (_) => const FakeReply(201, {
            'id': 'inv-1',
            'groupId': 'g-new',
            'groupName': 'Goa trip',
            'inviter': {'userId': meId, 'name': 'Aarav'},
            'invitee': {'userId': aditi, 'name': 'Aditi Rao'},
            'status': 'pending',
            'createdAt': '2026-12-12T10:00:00.000Z',
          }),
        );
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: [
          contactPickerProvider.overrideWithValue(
            () async => const PickedContact(
              name: 'Aditi Rao',
              numbers: ['98765 43210'],
            ),
          ),
        ],
      );
      await _fill(tester, 'Group name', 'Goa trip');
      await _tap(tester, find.text('Contacts'));
      // Nothing is sent before the group exists.
      expect(api.count('POST', '/v1/groups/g-new/invites/users'), 0);
      expect(_person('Aditi Rao'), findsOneWidget);
      await _tap(tester, find.text('Create and invite 1'));
      final create = api.requests.singleWhere(
        (r) => r.path == '/v1/groups' && r.method == 'POST',
      );
      expect((create.body! as Map)['memberUserIds'], isEmpty);
      expect(
        api.requests
            .singleWhere((r) => r.path == '/v1/groups/g-new/invites/users')
            .body,
        {'userId': aditi},
      );
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('invitees can be dropped, and refused invites are skipped', (
      tester,
    ) async {
      const people = {
        '+919876543210': ('00000000-0000-4000-8000-0000000000d4', 'Aditi Rao'),
        '+919876543211': ('00000000-0000-4000-8000-0000000000d5', 'Bina Das'),
        '+919876543212': ('00000000-0000-4000-8000-0000000000d6', 'Chirag Jha'),
      };
      final api = _api()
        ..on('POST', '/v1/people/lookup', (r) {
          final who = people[(r.body! as Map)['phone']]!;
          return FakeReply(200, {
            'onFincy': true,
            'userId': who.$1,
            'name': who.$2,
          });
        })
        ..on('POST', '/v1/groups/g-new/invites/users', (r) {
          final id = (r.body! as Map)['userId'];
          return id == '00000000-0000-4000-8000-0000000000d4'
              ? const FakeReply(409, {'error': 'reinvite_too_soon'})
              : const FakeReply(409, {'error': 'already_member'});
        });
      final picks = [
        for (final p in people.entries)
          PickedContact(name: p.value.$2, numbers: [p.key.substring(3)]),
      ];
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: [
          contactPickerProvider.overrideWithValue(
            () async => picks.removeAt(0),
          ),
        ],
      );
      await _fill(tester, 'Group name', 'Goa trip');
      for (var i = 0; i < 3; i++) {
        await _tap(tester, find.text('Contacts'));
      }
      expect(_person('Chirag Jha'), findsOneWidget);
      await _tap(tester, _person('Chirag Jha'));
      expect(_person('Chirag Jha'), findsNothing);
      await _tap(tester, find.text('Create and invite 2'));
      // Both refusals are skipped: the group is made, no error, one try each.
      expect(api.count('POST', '/v1/groups/g-new/invites/users'), 2);
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('a group name stops at what the server takes', (tester) async {
      await openSplits(tester, _api(), location: '/groups/new');
      await _fill(tester, 'Group name', 'a' * 80);
      final name = find.widgetWithText(TextField, 'Group name');
      expect(tester.widget<TextField>(name).controller!.text, 'a' * 60);
    });

    shellTest('a group needs a name; a failure can be retried', (tester) async {
      final api = _api(
        posts: [
          const FakeReply(500, {'error': 'x'}),
        ],
      );
      await openSplits(tester, api, location: '/groups/new');
      final create = find.widgetWithText(FincyButton, 'Name the group first');
      expect(tester.widget<FincyButton>(create).onPressed, isNull);
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, find.text('Create group'));
      expect(
        find.text('Could not create the group. Try again.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Create group'));
      expect(find.byType(GroupPage), findsOneWidget);
      // Both tries carry the form's one id.
      final ids = [
        for (final r in api.requests)
          if (r.method == 'POST' && r.path == '/v1/groups')
            (r.body! as Map)['clientId'],
      ];
      expect(ids, hasLength(2));
      expect(ids.toSet().single, isNotNull);
    });

    shellTest('a changed form after a lost reply updates the group it made', (
      tester,
    ) async {
      final api = _api(priya: true);
      var lost = true;
      api
        ..on('POST', '/v1/groups', (_) {
          if (lost) {
            lost = false;
            return const FakeReply(500, {'error': 'x'});
          }
          // The server answers with the group of the first try.
          return const FakeReply(201, {
            'id': 'g-new',
            'name': 'Flat',
            'memberCount': 1,
            'photoFileId': 'f-old',
          });
        })
        ..on('PATCH', '/v1/groups/g-new', (r) => groupReply('Goa trip'))
        ..on('GET', '/v1/groups/g-new', (r) => groupReply('Goa trip'))
        ..on(
          'POST',
          '/v1/groups/g-new/invites/users',
          (_) => const FakeReply(409, {'error': 'already_member'}),
        );
      await openSplits(tester, api, location: '/groups/new');
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, find.text('Create group'));
      await _fill(tester, 'Group name', 'Goa trip');
      await _tap(tester, _person('Rohan Mehta'));
      await _tap(tester, find.text('Create and invite 1'));
      expect(
        [
          for (final r in api.requests)
            if (r.path.startsWith('/v1/groups/g-new') && r.method != 'GET')
              r.body,
        ],
        [
          {'name': 'Goa trip'},
          {'photoFileId': null},
          {'userId': rohanId},
        ],
      );
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('a failure after the group was made does not make a second', (
      tester,
    ) async {
      final api = _api();
      final keys = _FlakyPending(await keysWithKabir(owes: 0));
      await openSplits(tester, api, location: '/groups/new', keys: keys);
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, _person('Kabir Shah'));
      keys.fail = true;
      await _tap(tester, find.text('Create group'));
      expect(
        find.text(
          'The group was created, but not everyone was added. Try again.',
        ),
        findsOneWidget,
      );
      keys.fail = false;
      await _tap(tester, find.text('Create group'));
      expect(api.count('POST', '/v1/groups'), 1);
      expect(find.byType(GroupPage), findsOneWidget);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['groups']! as Map)['g-new'], ['p-kabir']);
    });

    shellTest('Who\'s in counts the picks and tags each person', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(priya: true),
        location: '/groups/new',
        keys: await keysWithKabir(),
      );
      expect(find.text('Who\'s in?'), findsOneWidget);
      expect(find.text('0 picked'), findsOneWidget);
      // On Fincy, or not yet: the second is faded until picked.
      expect(find.text('On Fincy'), findsNWidgets(2));
      expect(find.text('Not on Fincy yet'), findsOneWidget);
      Finder faded(String name) =>
          find.descendant(of: _person(name), matching: find.byType(Opacity));
      expect(faded('Kabir Shah'), findsOneWidget);
      await _tap(tester, _person('Kabir Shah'));
      await _tap(tester, _person('Rohan Mehta'));
      expect(find.text('2 picked'), findsOneWidget);
      await _fill(tester, 'Group name', 'Flat');
      expect(find.text('Create and invite 1'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
      expect(faded('Kabir Shah'), findsNothing);
      await _tap(tester, _person('Rohan Mehta'));
      expect(find.text('1 picked'), findsOneWidget);
    });

    shellTest('the search narrows the people', (tester) async {
      await openSplits(
        tester,
        _api(priya: true),
        location: '/groups/new',
        keys: await keysWithKabir(),
      );
      final search = find.byKey(const ValueKey('new-group-search'));
      await tester.enterText(search, 'ROH');
      await tester.pumpAndSettle();
      expect(_person('Rohan Mehta'), findsOneWidget);
      expect(_person('Priya Nair'), findsNothing);
      expect(_person('Kabir Shah'), findsNothing);
      await tester.enterText(search, 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No match'), findsOneWidget);
      await tester.enterText(search, '');
      await tester.pumpAndSettle();
      expect(_person('Priya Nair'), findsOneWidget);
      expect(find.text('No match'), findsNothing);
    });

    shellTest('people are ordered by how often they were used', (tester) async {
      final keys = await keysWithKabir();
      await SplitSnapshotStore(keys, meId).write(
        const SplitSnapshot(
          meId: meId,
          groups: [],
          people: [],
          groupMembers: {},
          useCount: {'p-kabir': 9, priyaId: 5, rohanId: 1},
        ),
      );
      await openSplits(
        tester,
        _api(priya: true),
        location: '/groups/new',
        keys: keys,
      );
      bool before(String a, String b) {
        final x = tester.getTopLeft(_person(a));
        final y = tester.getTopLeft(_person(b));
        return x.dy < y.dy || (x.dy == y.dy && x.dx < y.dx);
      }

      expect(before('Kabir Shah', 'Priya Nair'), isTrue);
      expect(before('Priya Nair', 'Rohan Mehta'), isTrue);
    });

    shellTest('Contacts opens the picker and Number the typed fields', (
      tester,
    ) async {
      var picks = 0;
      await openSplits(
        tester,
        _api(),
        location: '/groups/new',
        overrides: [
          contactPickerProvider.overrideWithValue(() async {
            picks++;
            return null;
          }),
        ],
      );
      await _tap(tester, find.text('Number'));
      expect(find.text('Add someone'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Phone number'), findsOneWidget);
      expect(picks, 0);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Add someone'), findsNothing);
      await _tap(tester, find.text('Contacts'));
      expect(find.text('Add someone'), findsOneWidget);
      expect(picks, 1);
    });

    shellTest('adding someone already listed picks their tile once', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'POST',
          '/v1/people/lookup',
          (_) => const FakeReply(200, {
            'onFincy': true,
            'userId': rohanId,
            'name': 'Rohan Mehta',
            'orbHue': 'cyan',
          }),
        );
      await openSplits(
        tester,
        api,
        location: '/groups/new',
        overrides: [
          contactPickerProvider.overrideWithValue(
            () async => const PickedContact(
              name: 'Rohan Mehta',
              numbers: ['98765 43210'],
            ),
          ),
        ],
      );
      await _tap(tester, find.text('Contacts'));
      expect(_person('Rohan Mehta'), findsOneWidget);
      expect(find.text('1 picked'), findsOneWidget);
    });

    shellTest('tapping the orb asks for a photo, and backing out keeps none', (
      tester,
    ) async {
      var asked = 0;
      await openSplits(
        tester,
        _api(),
        location: '/groups/new',
        overrides: [
          photoPickerProvider.overrideWithValue((
            context, {
            required square,
          }) async {
            asked++;
            return null;
          }),
        ],
      );
      await _tap(tester, find.byIcon(Icons.photo_camera_outlined));
      expect(asked, 1);
      expect(find.text('Add photo'), findsOneWidget);
    });

    shellTest('the load error retries', (tester) async {
      final api = _api()
        ..reply('GET', '/v1/people', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api, location: '/groups/new');
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Name the group first'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light', (tester) async {
      await openSplits(
        tester,
        _api(priya: true),
        location: '/groups/new',
        keys: await keysWithKabir(),
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
    });
  });
}

/// A key store whose pending-people writes can be made to fail.
class _FlakyPending extends MemoryKeyStore {
  _FlakyPending(MemoryKeyStore from) {
    values.addAll(from.values);
  }

  bool fail = false;

  @override
  Future<void> write(String name, List<int> value) async {
    if (fail && name.startsWith('pending_people_')) throw StateError('disk');
    return super.write(name, value);
  }
}
