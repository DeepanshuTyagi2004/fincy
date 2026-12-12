import 'dart:convert';

import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

/// A backend where a posted group shows up in the next group list.
FakeApi _api({List<FakeReply>? posts}) {
  final groups = <Object?>[];
  final api = splitsApi(balances: [balance(rohanId, 'Rohan Mehta', 100)])
    ..on('GET', '/v1/groups', (_) => FakeReply(200, groups));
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
  return api;
}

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
      await _tap(tester, find.widgetWithText(FilterChip, 'Rohan Mehta'));
      await _tap(tester, find.text('Create group'));
      expect(api.requests.singleWhere((r) => r.method == 'POST').body, {
        'name': 'Goa trip',
        'memberUserIds': [rohanId],
      });
      // Back on the tab, with the group in the list (read again).
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(find.text('Goa trip'), findsOneWidget);
      expect(find.text('2 people'), findsOneWidget);
    });

    shellTest('not_connected says why, and Invite with a code goes on', (
      tester,
    ) async {
      final api = _api(
        posts: [
          const FakeReply(403, {'error': 'not_connected'}),
        ],
      );
      api.on(
        'POST',
        '/v1/groups/g-new/invites',
        (_) => const FakeReply(201, {
          'code': 'K7M2QX9P',
          'expiresAt': '2026-12-13T10:00:00.000Z',
        }),
      );
      await openSplits(tester, api, location: '/groups/new');
      await _fill(tester, 'Group name', 'Goa trip');
      await _tap(tester, find.widgetWithText(FilterChip, 'Rohan Mehta'));
      await _tap(tester, find.text('Create group'));
      expect(
        find.text(
          'You can add people you share a group with. Invite others with a code.',
        ),
        findsOneWidget,
      );
      expect(find.text('Could not create the group. Try again.'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('not-connected-invite')));
      // Made again without the person the server refused, then the invite.
      final posts = api.requests.where(
        (r) => r.method == 'POST' && r.path == '/v1/groups',
      );
      expect(posts.length, 2);
      expect((posts.last.body! as Map)['memberUserIds'], isEmpty);
      expect(find.text('K7M2 QX9P'), findsAny);
    });

    shellTest('a group of only the user is allowed', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/groups/new');
      expect(
        find.text(
          'Only you for now. People who join Fincy later can be added.',
        ),
        findsOneWidget,
      );
      await _fill(tester, 'Group name', 'Solo');
      await _tap(tester, find.text('Create group'));
      expect(
        (api.requests.singleWhere((r) => r.method == 'POST').body!
            as Map)['memberUserIds'],
        isEmpty,
      );
      expect(find.text('Solo'), findsOneWidget);
      expect(find.text('1 person'), findsOneWidget);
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
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      // The invite message opens; close it.
      expect(find.text('Invite to Fincy'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, 'Kabir Shah'))
            .selected,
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
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      // Nothing is sent before the group exists.
      expect(api.count('POST', '/v1/groups/g-new/invites/users'), 0);
      expect(find.widgetWithText(FilterChip, 'Aditi Rao'), findsOneWidget);
      await _tap(tester, find.text('Create group'));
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
      expect(find.byType(SplitsPage), findsOneWidget);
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
        await _tap(tester, find.text('Add person'));
        await _tap(tester, find.text('Pick from contacts'));
      }
      expect(find.widgetWithText(FilterChip, 'Chirag Jha'), findsOneWidget);
      await _tap(tester, find.widgetWithText(FilterChip, 'Chirag Jha'));
      expect(find.widgetWithText(FilterChip, 'Chirag Jha'), findsNothing);
      await _tap(tester, find.text('Create group'));
      // Both refusals are skipped: the group is made, no error, one try each.
      expect(api.count('POST', '/v1/groups/g-new/invites/users'), 2);
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('a group needs a name; a failure can be retried', (tester) async {
      final api = _api(
        posts: [
          const FakeReply(500, {'error': 'x'}),
        ],
      );
      await openSplits(tester, api, location: '/groups/new');
      await _tap(tester, find.text('Create group'));
      expect(find.text('Give the group a name.'), findsOneWidget);
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, find.text('Create group'));
      expect(
        find.text('Could not create the group. Try again.'),
        findsOneWidget,
      );
      await _tap(tester, find.text('Create group'));
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('a failure after the group was made does not make a second', (
      tester,
    ) async {
      final api = _api();
      final keys = _FlakyPending(await keysWithKabir(owes: 0));
      await openSplits(tester, api, location: '/groups/new', keys: keys);
      await _fill(tester, 'Group name', 'Flat');
      await _tap(tester, find.widgetWithText(FilterChip, 'Kabir Shah'));
      keys.fail = true;
      await _tap(tester, find.text('Create group'));
      expect(
        find.text('Could not create the group. Try again.'),
        findsOneWidget,
      );
      keys.fail = false;
      await _tap(tester, find.text('Create group'));
      expect(api.count('POST', '/v1/groups'), 1);
      expect(find.byType(SplitsPage), findsOneWidget);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['groups']! as Map)['g-new'], ['p-kabir']);
    });

    shellTest('the load error retries', (tester) async {
      final api = _api()
        ..reply('GET', '/v1/balances', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api, location: '/groups/new');
      expect(find.byType(ErrorState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Create group'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light', (tester) async {
      await openSplits(
        tester,
        _api(),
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
