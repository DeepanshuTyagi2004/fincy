import 'dart:convert';

import 'package:fincy/features/splits/countdown_page.dart';
import 'package:fincy/features/splits/limit_page.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/dot_matrix.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _post = '/v1/splits';

FakeApi _api({List<FakeReply>? posts}) {
  final api = splitsApi()
    ..on(
      'POST',
      '/v1/splits/ticket',
      (_) => const FakeReply(200, {'ticket': 'tk-1'}),
    );
  if (posts == null) {
    api.on('POST', _post, (_) => const FakeReply(201, {}));
  } else {
    api.reply('POST', _post, posts);
  }
  return api;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _chip(String name) => find.widgetWithText(FilterChip, name);

Future<void> _fill(WidgetTester tester, String label, String value) async {
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pumpAndSettle();
}

List<SeenRequest> _posts(FakeApi api) =>
    api.requests.where((r) => r.method == 'POST' && r.path == _post).toList();

Map<String, Object?> _body(SeenRequest r) => r.body! as Map<String, Object?>;

void main() {
  group('new split', () {
    shellTest('splits equally and saves; remainder paise are deterministic', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _fill(tester, 'What was it for?', 'Dinner');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Priya Nair'));
      expect(find.text('+₹667', findRichText: true), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(_body(_posts(api).single), {
        'paise': 100000,
        'note': 'Dinner',
        'payerUserId': meId,
        'shares': [
          {'userId': meId, 'paise': 33334},
          {'userId': rohanId, 'paise': 33333},
          {'userId': priyaId, 'paise': 33333},
        ],
      });
      // Back on the Splits tab (opened directly, so it went there).
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('not_connected says why and offers the invite-code route', (
      tester,
    ) async {
      final api = _api(
        posts: [
          const FakeReply(403, {'error': 'not_connected'}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(
        find.text(
          'You can add people you share a group with. Invite others with a code.',
        ),
        findsOneWidget,
      );
      expect(find.text('Could not save the split. Try again.'), findsNothing);
      await _tap(tester, find.byKey(const ValueKey('not-connected-invite')));
      expect(find.byType(NewGroupPage), findsOneWidget);
    });

    shellTest('asks for an amount and a person first', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _tap(tester, find.text('Save split'));
      expect(find.text('Enter the bill amount first.'), findsOneWidget);
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Pick at least one person to split with.'),
        findsOneWidget,
      );
      expect(_posts(api), isEmpty);
    });

    shellTest('custom amounts must add up', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Custom'));
      final mine = find.widgetWithText(TextField, '500');
      expect(mine, findsNWidgets(2));
      await tester.enterText(mine.first, '600');
      await tester.pumpAndSettle();
      expect(find.text('The shares must add up to ₹1,000.00.'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(find.text('The shares must add up to ₹1,000.00.'), findsWidgets);
      expect(_posts(api), isEmpty);
      await tester.enterText(find.byType(TextField).at(3), '400');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      expect(
        (_body(_posts(api).single)['shares']! as List).map(
          (s) => (s as Map)['paise'],
        ),
        [60000, 40000],
      );
    });

    shellTest('switching back to equal and changing people resets custom', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Custom'));
      await _tap(tester, _chip('Priya Nair'));
      expect(find.widgetWithText(TextField, '300'), findsNWidgets(3));
      await _fill(tester, 'Amount (₹)', '600');
      expect(find.widgetWithText(TextField, '200'), findsNWidgets(3));
      await _tap(tester, _chip('Priya Nair'));
      await _tap(tester, find.text('Equally'));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('₹300', findRichText: true), findsNWidgets(2));
      expect(find.text('+₹300', findRichText: true), findsOneWidget);
    });

    shellTest('a person not on Fincy stays on this device', (tester) async {
      final api = _api();
      final keys = await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '810');
      await _tap(tester, find.text('Add someone not on Fincy'));
      await _tap(tester, find.text('Add'));
      expect(find.text('Enter a name and a phone number.'), findsOneWidget);
      await _fill(tester, 'Name', 'Kabir Shah');
      await _fill(tester, 'Phone number', '+919811111111');
      expect(find.text('Their number stays on this phone.'), findsOneWidget);
      await _tap(tester, find.text('Add'));
      expect(_chip('Kabir Shah'), findsOneWidget);
      expect(tester.widget<FilterChip>(_chip('Kabir Shah')).selected, isTrue);
      expect(find.text('Not on Fincy yet'), findsOneWidget);
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));

      // Three ways: 270 each. The server gets the bill without Kabir.
      final body = _body(_posts(api).single);
      expect(body['paise'], 54000);
      expect((body['shares']! as List).length, 2);
      expect(
        jsonEncode(api.requests.map((r) => r.body).toList()),
        isNot(contains('Kabir')),
      );
      expect(
        jsonEncode(api.requests.map((r) => r.body).toList()),
        isNot(contains('9811111111')),
      );
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      final entries = (saved as Map)['entries']! as List;
      expect(entries.single['paise'], 27000);
      expect((saved['members']! as List).single['phone'], '+919811111111');
    });

    shellTest('adding a person in custom mode gives them an empty share', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Custom'));
      await _tap(tester, find.text('Add someone not on Fincy'));
      await _fill(tester, 'Name', 'Kabir');
      await _fill(tester, 'Phone number', '98');
      await _tap(tester, find.text('Add'));
      // 50 + 50 + 0 still adds up.
      expect(find.text('The shares must add up to ₹100.00.'), findsNothing);
      expect(find.widgetWithText(TextField, '50'), findsNWidgets(2));
    });

    shellTest('only a pending person at zero for me saves on the device', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(tester, api, location: '/split/new', keys: keys);
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, find.text('Custom'));
      await tester.enterText(find.byType(TextField).at(2), '0');
      await tester.enterText(find.byType(TextField).at(3), '100');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Save split'));
      expect(_posts(api), isEmpty);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['entries']! as List).single['paise'], 10000);
    });

    shellTest('only people not on Fincy: no server call at all', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(tester, api, location: '/split/new', keys: keys);
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, find.text('Save split'));
      expect(_posts(api), isEmpty);
      expect(api.count('POST', '/v1/splits/ticket'), 0);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['entries']! as List).single['paise'], 5000);
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('a blocked mixed split saves nothing on the device', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(402, {'error': 'split_limit'}),
        ],
      );
      final keys = await keysWithKabir(owes: 0);
      await openSplits(tester, api, location: '/split/new', keys: keys);
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, find.text('Save split'));
      expect(find.byType(LimitPage), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      // The form is intact and nothing was written for Kabir.
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(tester.widget<FilterChip>(_chip('Kabir Shah')).selected, isTrue);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect((saved as Map)['entries'], isEmpty);
    });

    shellTest('people not on Fincy in a group stay in its splits', (
      tester,
    ) async {
      final api = _api();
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
      await openSplits(tester, api, location: '/split/new', keys: keys);
      await _fill(tester, 'Amount (₹)', '1200');
      await _tap(tester, _chip('Flat 302'));
      expect(tester.widget<FilterChip>(_chip('Kabir Shah')).selected, isTrue);
      // It cannot be switched off.
      await _tap(tester, _chip('Kabir Shah'));
      expect(tester.widget<FilterChip>(_chip('Kabir Shah')).selected, isTrue);
      await _tap(tester, find.text('Save split'));
      final body = _body(_posts(api).single);
      expect(body['groupId'], flatId);
      // Four ways: 300 each; the server gets three of them.
      expect(body['paise'], 90000);
      expect((body['shares']! as List), hasLength(3));
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['entries']! as List).single['paise'], 30000);
    });

    shellTest('a person picked before choosing a group stays in the split', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(tester, api, location: '/split/new', keys: keys);
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, _chip('Flat 302'));
      expect(tester.widget<FilterChip>(_chip('Kabir Shah')).selected, isTrue);
      await _tap(tester, find.text('Save split'));
      final body = _body(_posts(api).single);
      expect(body['groupId'], flatId);
      expect((body['shares']! as List), hasLength(3));
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect(((saved as Map)['entries']! as List).single['paise'], 22500);
    });

    shellTest('a group split sends the group and every member', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Flat 302'));
      expect(find.widgetWithText(FilterChip, 'Rohan Mehta'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      final body = _body(_posts(api).single);
      expect(body['groupId'], flatId);
      expect((body['shares']! as List).map((s) => (s as Map)['paise']), [
        30000,
        30000,
        30000,
      ]);
    });

    shellTest('deselecting the group goes back to people', (tester) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _tap(tester, _chip('Flat 302'));
      await _tap(tester, _chip('Flat 302'));
      expect(tester.widget<FilterChip>(_chip('Rohan Mehta')).selected, isFalse);
    });

    shellTest('a network error shows a message and can retry', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(201, {}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(find.text('Could not save the split. Try again.'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(_posts(api), hasLength(2));
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('starts from a transaction with its amount and payee', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(),
        location: '/txn/3',
        messages: sampleMessages,
      );
      await _tap(tester, find.text('Split this'));
      expect(find.byType(NewSplitPage), findsOneWidget);
      final amount = tester.widget<TextField>(
        find.widgetWithText(TextField, 'Amount (₹)'),
      );
      expect(amount.controller!.text, isNotEmpty);
      final note = tester.widget<TextField>(
        find.widgetWithText(TextField, 'What was it for?'),
      );
      expect(note.controller!.text, isNotEmpty);
    });

    shellTest('with no groups the group section is left out', (tester) async {
      await openSplits(tester, _api(), location: '/split/new');
      expect(find.byType(ActionChip), findsOneWidget);
      await openSplits(tester, splitsApi(groups: []), location: '/split/new');
      expect(find.text('Groups'), findsNothing);
    });

    shellTest('the load error retries', (tester) async {
      final api = _api()
        ..reply('GET', '/v1/groups', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api, location: '/split/new');
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Save split'), findsOneWidget);
    });

    shellTest('fits at 2.0 scale on a 320 phone, light, with custom', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        keys: await keysWithKabir(),
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Kabir Shah'));
      await _tap(tester, find.text('Custom'));
      expect(tester.takeException(), isNull);
    });
  });

  group('countdown and block', () {
    shellTest(
      '409 starts the countdown; after 10 s the split saves with the ticket',
      (tester) async {
        final api = _api(
          posts: const [
            FakeReply(409, {'error': 'countdown_required'}),
            FakeReply(201, {}),
          ],
        );
        await openSplits(tester, api, location: '/split/new');
        await _fill(tester, 'Amount (₹)', '100');
        await _tap(tester, _chip('Rohan Mehta'));
        await _tap(tester, find.text('Save split'));

        expect(find.byType(CountdownPage), findsOneWidget);
        expect(api.count('POST', '/v1/splits/ticket'), 1);
        expect(find.text('One moment'), findsOneWidget);
        expect(find.text('seconds to go'), findsOneWidget);
        Finder digits(String t) => find.byWidgetPredicate(
          (w) => w is DotMatrix && w.semanticsLabel == t,
        );
        expect(digits('10'), findsOneWidget);
        final save = find.widgetWithText(FincyButton, 'Save split');
        expect(tester.widget<FincyButton>(save).onPressed, isNull);
        await tester.pump(const Duration(seconds: 4));
        expect(digits('6'), findsOneWidget);
        await tester.pump(const Duration(seconds: 6));
        expect(digits('0'), findsOneWidget);
        expect(tester.widget<FincyButton>(save).onPressed, isNotNull);
        await tester.tap(save);
        await tester.pumpAndSettle();

        final posts = _posts(api);
        expect(posts, hasLength(2));
        expect(_body(posts[0]).containsKey('ticket'), isFalse);
        expect(_body(posts[1])['ticket'], 'tk-1');
        expect(_body(posts[1])['waited'], isTrue);
        expect(find.byType(SplitsPage), findsOneWidget);
      },
    );

    shellTest('going back from the countdown cancels the save', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(_posts(api), hasLength(1));
      expect(
        tester
            .widget<FincyButton>(find.widgetWithText(FincyButton, 'Save split'))
            .onPressed,
        isNotNull,
      );
    });

    shellTest('a refused ticket asks again instead of looping', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
          FakeReply(409, {'error': 'countdown_required'}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      await tester.pump(const Duration(seconds: 10));
      await tester.tap(find.widgetWithText(FincyButton, 'Save split'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(find.text('Could not save the split. Try again.'), findsOneWidget);
    });

    shellTest('a ticket that fails to load can retry or cancel', (
      tester,
    ) async {
      final api =
          _api(
            posts: const [
              FakeReply(409, {'error': 'countdown_required'}),
            ],
          )..reply('POST', '/v1/splits/ticket', const [
            FakeReply(500, {'error': 'x'}),
            FakeReply(200, {'ticket': 'tk-2'}),
          ]);
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(find.text('Could not start the countdown'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('One moment'), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
    });

    shellTest('cancel on a failed ticket goes back', (tester) async {
      final api =
          _api(
            posts: const [
              FakeReply(409, {'error': 'countdown_required'}),
            ],
          )..reply('POST', '/v1/splits/ticket', const [
            FakeReply(500, {'error': 'x'}),
          ]);
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
    });

    shellTest('Go unlimited on the countdown opens the paywall route', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(409, {'error': 'countdown_required'}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      await tester.tap(find.text('Go unlimited'));
      await tester.pumpAndSettle();
      expect(find.byType(CountdownPage), findsNothing);
      await tester.pump(const Duration(seconds: 10));
    });

    shellTest('402 opens the block screen; Not now goes back', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(402, {'error': 'split_limit'}),
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(find.byType(LimitPage), findsOneWidget);
      expect(find.text("You've used today's free splits"), findsOneWidget);
      expect(find.text('3 free'), findsOneWidget);
      expect(find.text('2 after a wait'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(api.count('POST', '/v1/splits/ticket'), 0);
    });

    shellTest('Go unlimited on the block screen opens the paywall route', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/limit');
      await tester.tap(find.text('Go unlimited'));
      await tester.pumpAndSettle();
      expect(find.byType(LimitPage), findsNothing);
    });

    shellTest('block and countdown fit 2.0 scale on a 320 phone, light', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(),
        location: '/split/limit',
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      await openSplits(
        tester,
        _api(),
        location: '/split/wait',
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(seconds: 10));
    });
  });
}
