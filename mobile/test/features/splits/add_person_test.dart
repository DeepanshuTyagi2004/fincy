import 'dart:convert';

import 'package:fincy/features/splits/contact_picker.dart';
import 'package:fincy/features/splits/phone_number.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy/widgets/fincy_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _aditiId = '00000000-0000-4000-8000-0000000000d4';
const _note =
    "Fincy checks the number you pick to see if they're on Fincy. "
    'Numbers of people not on Fincy stay on your phone.';

Map<String, Object?> _invite({String? groupId}) => {
  'id': 'inv-new',
  'groupId': ?groupId,
  'groupName': groupId == null ? null : 'Flat 302',
  'inviter': {'userId': meId, 'name': 'Aarav'},
  'invitee': {'userId': _aditiId, 'name': 'Aditi Rao', 'orbHue': 'azure'},
  'status': 'pending',
  'createdAt': '2026-12-12T10:00:00.000Z',
};

FakeApi _api({
  bool onFincy = true,
  FakeReply? groupInvite,
  FakeReply? connect,
}) {
  final api = splitsApi()
    ..on(
      'POST',
      '/v1/people/lookup',
      (_) => FakeReply(
        200,
        onFincy
            ? {'onFincy': true, 'userId': _aditiId, 'name': 'Aditi Rao'}
            : {'onFincy': false},
      ),
    )
    ..on(
      'POST',
      '/v1/groups/$flatId/invites/users',
      (_) => groupInvite ?? FakeReply(201, _invite(groupId: flatId)),
    )
    ..on(
      'POST',
      '/v1/connections',
      (_) => connect ?? FakeReply(201, _invite()),
    );
  return api;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _openFromGroup(
  WidgetTester tester,
  FakeApi api,
  ContactPicker picker,
) async {
  // A second run must not keep the settings page of the first.
  await tester.pumpWidget(const SizedBox());
  await openSplits(
    tester,
    api,
    location: '/group/$flatId',
    overrides: [contactPickerProvider.overrideWithValue(picker)],
  );
  await tester.tap(find.byTooltip('Group settings'));
  await tester.pumpAndSettle();
  await _tap(tester, find.text('Add people'));
}

Future<PickedContact?> _aditi() async =>
    const PickedContact(name: 'Aditi Rao', numbers: ['098765 43210']);

void main() {
  group('normalizeIndianPhone', () {
    test('normalizeIndianPhone formats', () {
      expect(normalizeIndianPhone('98765 43210'), '+919876543210');
      expect(normalizeIndianPhone('09876543210'), '+919876543210');
      expect(normalizeIndianPhone('919876543210'), '+919876543210');
      expect(normalizeIndianPhone('+91 (98765) 43-210'), '+919876543210');
      expect(normalizeIndianPhone('+14155550123'), '+14155550123');
      expect(normalizeIndianPhone('12345'), isNull);
      expect(normalizeIndianPhone('5876543210'), isNull);
      expect(normalizeIndianPhone('abc'), isNull);
      expect(normalizeIndianPhone(''), isNull);
    });
  });

  group('add person', () {
    shellTest('someone saved as not on Fincy who has joined is connected '
        'when picked from the list (#43)', (tester) async {
      final api = _api(connect: const FakeReply(200, {'connected': true}));
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: await keysWithKabir(owes: 0),
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.widgetWithText(ListRow, 'Kabir Shah'));
      expect(
        api.requests.singleWhere((r) => r.path == '/v1/people/lookup').body,
        {'phone': '+919811111111'},
      );
      expect(
        api.requests.singleWhere((r) => r.path == '/v1/connections').body,
        {'userId': _aditiId},
      );
      // The Fincy person is picked, so nothing asks for them to join.
      expect(find.widgetWithText(FincyChip, 'Aditi Rao'), findsOneWidget);
      expect(find.textContaining('needs to join'), findsNothing);
    });

    for (final (name, onFincy) in [('still is not', false), ('has', true)]) {
      shellTest('picking the chip of someone saved as not on Fincy who $name '
          'joined (#43)', (tester) async {
        final api = _api(
          onFincy: onFincy,
          connect: const FakeReply(200, {'connected': true}),
        );
        await openSplits(
          tester,
          api,
          location: '/split/new',
          keys: await keysWithKabir(owes: 0),
        );
        await _tap(tester, find.widgetWithText(FincyChip, 'Kabir Shah'));
        expect(api.count('POST', '/v1/people/lookup'), 1);
        expect(api.count('POST', '/v1/connections'), onFincy ? 1 : 0);
        FincyChip chip(String who) =>
            tester.widget(find.widgetWithText(FincyChip, who));
        expect(chip('Kabir Shah').selected, !onFincy);
        if (onFincy) expect(chip('Aditi Rao').selected, isTrue);
      });
    }

    shellTest(
      'picked Fincy contact sends group invite and shows sent message',
      (tester) async {
        final api = _api();
        await _openFromGroup(tester, api, _aditi);
        expect(find.text(_note), findsOneWidget);
        await _tap(tester, find.text('Pick from contacts'));
        final lookup = api.requests.singleWhere(
          (r) => r.path == '/v1/people/lookup',
        );
        // Only the number the user picked goes to the server, normalised.
        expect(lookup.body, {'phone': '+919876543210'});
        final invite = api.requests.singleWhere(
          (r) => r.path == '/v1/groups/$flatId/invites/users',
        );
        expect(invite.body, {'userId': _aditiId});
        expect(
          find.text("Invite sent to Aditi Rao. They'll join once they accept."),
          findsOneWidget,
        );
      },
    );

    shellTest('a contact with several numbers asks which one', (tester) async {
      final api = _api();
      await _openFromGroup(
        tester,
        api,
        () async => const PickedContact(
          name: 'Aditi Rao',
          numbers: ['98765 43210', '+91 99999 11111'],
        ),
      );
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Which number?'), findsOneWidget);
      expect(api.count('POST', '/v1/people/lookup'), 0);
      await _tap(tester, find.text('+91 99999 11111'));
      expect(
        api.requests.singleWhere((r) => r.path == '/v1/people/lookup').body,
        {'phone': '+919999911111'},
      );
    });

    shellTest('a declined invite says to try tomorrow', (tester) async {
      final api = _api(
        groupInvite: const FakeReply(409, {'error': 'reinvite_too_soon'}),
      );
      await _openFromGroup(tester, api, _aditi);
      await _tap(tester, find.text('Pick from contacts'));
      expect(
        find.text(
          'You can invite Aditi Rao again 24 hours after the last invite was '
          'declined or cancelled.',
        ),
        findsOneWidget,
      );
    });

    shellTest('outside a group it sends a connection request', (tester) async {
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(_aditi)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(
        api.requests.singleWhere((r) => r.path == '/v1/connections').body,
        {'userId': _aditiId},
      );
      expect(
        find.text('Request sent to Aditi Rao. You can split once they accept.'),
        findsOneWidget,
      );
    });

    shellTest('non-Fincy contact saved locally and invite sheet opens', (
      tester,
    ) async {
      final api = _api(onFincy: false);
      final keys = await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(_aditi)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Invite to Fincy'), findsOneWidget);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      final member = ((saved as Map)['members']! as List).single as Map;
      expect(member['name'], 'Aditi Rao');
      expect(member['phone'], '+919876543210');
      // Nothing about the person went to the server but the lookup number.
      for (final r in api.requests.where((r) => r.method == 'POST')) {
        expect(r.path, '/v1/people/lookup');
        expect(r.body, {'phone': '+919876543210'});
      }
    });

    shellTest('a typed number is checked before it is kept', (tester) async {
      final api = _api(onFincy: false);
      final keys = await openSplits(tester, api, location: '/split/new');
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Type a number'));
      await _tap(tester, find.text('Check number'));
      expect(find.text('Enter a name and a phone number.'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Name'), 'Kabir');
      await tester.enterText(
        find.widgetWithText(TextField, 'Phone number'),
        '12',
      );
      await _tap(tester, find.text('Check number'));
      expect(find.text('Enter a valid Indian mobile number.'), findsOneWidget);
      expect(api.count('POST', '/v1/people/lookup'), 0);
      await tester.enterText(
        find.widgetWithText(TextField, 'Phone number'),
        '98111 11111',
      );
      await _tap(tester, find.text('Check number'));
      expect(find.text('Invite to Fincy'), findsOneWidget);
      expect(keys.values['pending_people_$meId'], isNotNull);
    });

    shellTest('a person not on Fincy added in a split is blocked at save', (
      tester,
    ) async {
      final api = _api(onFincy: false);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(_aditi)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      // Close the invite sheet.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Amount (₹)'),
        '100',
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Aditi Rao needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(api.count('POST', '/v1/splits'), 0);
    });

    shellTest('the lookup failing says so and keeps nothing', (tester) async {
      final api = _api()
        ..on('POST', '/v1/people/lookup', (_) => const FakeReply(500, {}));
      final keys = await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(_aditi)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(
        find.text('Could not check that number. Try again.'),
        findsOneWidget,
      );
      expect(keys.values['pending_people_$meId'], isNull);
    });

    shellTest('closing the contact picker changes nothing', (tester) async {
      final api = _api();
      await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(() async => null)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(api.count('POST', '/v1/people/lookup'), 0);
      expect(find.text(_note), findsOneWidget);
    });

    shellTest('a contact picker that fails, or has no number, says so', (
      tester,
    ) async {
      var calls = 0;
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        overrides: [
          contactPickerProvider.overrideWithValue(() async {
            calls++;
            if (calls == 1) throw StateError('no picker');
            return const PickedContact(name: 'Nobody', numbers: []);
          }),
        ],
      );
      const failed = 'Could not open your contacts. Type the number instead.';
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text(failed), findsOneWidget);
      await _tap(tester, find.text('Pick from contacts'));
      expect(calls, 2);
      expect(
        find.text('That contact has no phone number. Type it instead.'),
        findsOneWidget,
      );
    });

    shellTest('closing the number choice looks nothing up', (tester) async {
      final api = _api();
      await _openFromGroup(
        tester,
        api,
        () async => const PickedContact(
          name: 'Aditi Rao',
          numbers: ['98765 43210', '+91 99999 11111'],
        ),
      );
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Which number?'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.text('Which number?'), findsNothing);
      expect(api.count('POST', '/v1/people/lookup'), 0);
      // The sheet is usable again.
      expect(
        tester
            .widget<ListRow>(find.byKey(const ValueKey('add-person-contacts')))
            .onTap,
        isNotNull,
      );
    });

    shellTest(
      'an already connected person with no balance is picked at once and '
      'gets their share',
      (tester) async {
        final api = _api(connect: const FakeReply(200, {'connected': true}))
          ..reply('POST', '/v1/splits', [splitSaved]);
        await openSplits(
          tester,
          api,
          location: '/split/new',
          overrides: [contactPickerProvider.overrideWithValue(_aditi)],
        );
        await _tap(tester, find.text('Add person'));
        await _tap(tester, find.text('Pick from contacts'));
        expect(find.text('Pick from contacts'), findsNothing);
        // Not in the balances: shown from the pick itself, ticked.
        final chip = find.widgetWithText(FincyChip, 'Aditi Rao');
        expect(tester.widget<FincyChip>(chip).selected, isTrue);
        await tester.enterText(
          find.widgetWithText(TextField, 'Amount (₹)'),
          '100',
        );
        await tester.pumpAndSettle();
        // The "already connected" note covers the button until it goes.
        await tester.pump(const Duration(seconds: 6));
        await _tap(tester, find.text('Save split'));
        final body =
            api.requests
                    .lastWhere(
                      (r) => r.method == 'POST' && r.path == '/v1/splits',
                    )
                    .body!
                as Map<String, Object?>;
        expect([
          for (final s in body['shares']! as List) (s as Map)['userId'],
        ], containsAll([meId, _aditiId]));
      },
    );

    shellTest('a person with no balance who is connected is listed to pick', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'GET',
          '/v1/people',
          (_) => const FakeReply(200, [
            {'userId': _aditiId, 'name': 'Aditi Rao', 'orbHue': 'azure'},
          ]),
        );
      await openSplits(tester, api, location: '/split/new');
      expect(find.widgetWithText(FincyChip, 'Aditi Rao'), findsOneWidget);
    });

    shellTest('a request sent and not answered shows as invited, waiting', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'GET',
          '/v1/invites',
          (_) => FakeReply(200, {
            'incoming': <Object>[],
            'outgoing': [_invite()],
          }),
        );
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, find.text('Add person'));
      expect(find.text('Aditi Rao'), findsOneWidget);
      expect(find.text('Invited, waiting'), findsOneWidget);
    });

    shellTest('already in the group, and a failed invite, say so', (
      tester,
    ) async {
      final api = _api(
        groupInvite: const FakeReply(409, {'error': 'already_member'}),
      );
      await _openFromGroup(tester, api, _aditi);
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Aditi Rao is already in this group.'), findsOneWidget);

      final broken = _api(groupInvite: const FakeReply(500, {}));
      await _openFromGroup(tester, broken, _aditi);
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Check your connection and try again.'), findsOneWidget);
    });

    shellTest('a number already kept on this phone is not kept twice', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        _api(onFincy: false),
        location: '/split/new',
        keys: keys,
        overrides: [
          contactPickerProvider.overrideWithValue(
            () async =>
                const PickedContact(name: 'Kabir S', numbers: ['98111 11111']),
          ),
        ],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('Invite to Fincy'), findsOneWidget);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['members']! as List), hasLength(1));
    });

    shellTest('the sheet lists people to search and pick', (tester) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        _api(onFincy: false),
        location: '/split/new',
        keys: keys,
      );
      await _tap(tester, find.text('Add person'));
      expect(find.text('Rohan Mehta'), findsWidgets);
      expect(find.text('Kabir Shah'), findsWidgets);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search people'),
        'zzz',
      );
      await tester.pumpAndSettle();
      expect(find.text('No one matches.'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Search people'),
        'kab',
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ListRow, 'Rohan Mehta'), findsNothing);
      await _tap(tester, find.widgetWithText(ListRow, 'Kabir Shah'));
      // Back on the form with Kabir picked.
      expect(find.text('Which number?'), findsNothing);
      expect(
        tester
            .widget<FincyChip>(find.widgetWithText(FincyChip, 'Kabir Shah'))
            .selected,
        isTrue,
      );
    });

    shellTest('a known person picked in a group is invited', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await tester.tap(find.byTooltip('Group settings'));
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Add people'));
      await _tap(tester, find.widgetWithText(ListRow, 'Rohan Mehta'));
      expect(
        api.requests
            .singleWhere((r) => r.path == '/v1/groups/$flatId/invites/users')
            .body,
        {'userId': rohanId},
      );
    });

    shellTest('a known person picked outside a group is picked at once', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.widgetWithText(ListRow, 'Rohan Mehta'));
      expect(find.text('Pick from contacts'), findsNothing);
      expect(api.count('POST', '/v1/connections'), 0);
    });

    shellTest('your own number is not added', (tester) async {
      final api = _api()
        ..on(
          'POST',
          '/v1/people/lookup',
          (_) => const FakeReply(200, {'onFincy': false, 'self': true}),
        );
      final keys = await openSplits(
        tester,
        api,
        location: '/split/new',
        overrides: [contactPickerProvider.overrideWithValue(_aditi)],
      );
      await _tap(tester, find.text('Add person'));
      await _tap(tester, find.text('Pick from contacts'));
      expect(find.text('That is your own number.'), findsOneWidget);
      expect(keys.values['pending_people_$meId'], isNull);
      expect(find.text('Invite to Fincy'), findsNothing);
    });
  });
}
