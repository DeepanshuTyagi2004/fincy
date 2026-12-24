import 'dart:convert';

import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/splits/countdown_page.dart';
import 'package:fincy/features/splits/limit_page.dart';
import 'package:fincy/features/splits/new_split_page.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/split_how.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/splits_widgets.dart' show PersonOrb;
import 'package:fincy/widgets/fincy_bottom_sheet.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:fincy/widgets/fincy_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../support/amount_field.dart';
import '../../support/split_pad.dart';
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
    api.on('POST', _post, (_) => splitSaved);
  } else {
    api.reply('POST', _post, posts);
  }
  return api;
}

Future<void> _tap(WidgetTester tester, Finder finder) =>
    tapPastPad(tester, finder);

/// The group to pick, by name (the picked one also shows on its own card).
Finder _group(String name) => find.ancestor(
  of: find.text(name),
  matching: find.byWidgetPredicate(
    (w) => w is FincyCard && '${w.key}'.contains('split-group-'),
  ),
);

Finder _chip(String name) => find.widgetWithText(PersonGridTile, name);

Future<void> _fill(WidgetTester tester, String label, String value) async {
  if (label == 'Amount (₹)') return typeAmount(tester, value);
  await tester.enterText(find.widgetWithText(TextField, label), value);
  await tester.pumpAndSettle();
}

Finder _howRow(String summary) => find.text(summary);

Finder _tab(int i) => find.byKey(ValueKey('split-how-tab-$i'));

/// Opens the How to split step, picks the Exact tab and types an amount per
/// person (`{id: text}`), then Done.
Future<void> _exact(WidgetTester tester, Map<String, String> amounts) async {
  await _tap(tester, _howRow('Paid by you · split equally'));
  await showWays(tester);
  await _tap(tester, _tab(1));
  for (final e in amounts.entries) {
    await splitPadType(tester, e.key, e.value);
  }
  await tester.pumpAndSettle();
  await _tap(tester, find.byKey(const ValueKey('split-how-done')));
}

List<SeenRequest> _posts(FakeApi api) =>
    api.requests.where((r) => r.method == 'POST' && r.path == _post).toList();

/// The body without the form's id, which is random.
Map<String, Object?> _body(SeenRequest r) =>
    {...r.body! as Map<String, Object?>}..remove('clientId');

final _bought = StateProvider<bool>((_) => false);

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
      // One pays a paisa more, so it is "about".
      expect(find.text('3 people · about ₹333.33 each'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(_body(_posts(api).single), {
        'paise': 100000,
        'note': 'Dinner',
        'payerUserId': meId,
        'occurredOn': isA<String>(),
        'shares': [
          {'userId': meId, 'paise': 33334},
          {'userId': rohanId, 'paise': 33333},
          {'userId': priyaId, 'paise': 33333},
        ],
      });
      // The receipt, then back on the Splits tab.
      await _tap(tester, find.byKey(const ValueKey('saved-done')));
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
          'You can only split with people in a group with you or who accepted '
          'your request. Create a group to invite them.',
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

    shellTest('a split nobody else shares says what to change', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _howRow('Paid by you · split equally'));
      await showWays(tester);
      await _tap(tester, find.byKey(const ValueKey('split-how-in-$rohanId')));
      await _tap(tester, find.byKey(const ValueKey('split-how-done')));
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Give someone else a share of this split.'),
        findsOneWidget,
      );
      expect(_posts(api), isEmpty);
    });

    shellTest('the how row replaces Equally and Custom and opens the step', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      expect(find.text('Equally'), findsNothing);
      expect(find.text('Custom'), findsNothing);
      expect(find.widgetWithText(TextField, 'Amount (₹)'), findsOneWidget);
      expect(
        find.widgetWithText(TextField, 'What was it for?'),
        findsOneWidget,
      );
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _howRow('Paid by you · split equally'));
      expect(find.byType(SplitHow), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(SplitHow),
          matching: find.byType(FincyBottomSheet),
        ),
        findsOneWidget,
      );
      await _tap(tester, find.byKey(const ValueKey('split-how-back')));
      expect(find.byType(SplitHow), findsNothing);
    });

    shellTest('the how row asks for the amount first', (tester) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _tap(tester, _howRow('Paid by you · split equally'));
      expect(find.text('Enter the bill amount first.'), findsOneWidget);
      expect(find.byType(SplitHow), findsNothing);
    });

    shellTest('someone else paid: rows and footer say who owes whom', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1200');
      await _tap(tester, _chip('Rohan Mehta'));
      expect(find.text('Paid the bill'), findsOneWidget);
      expect(find.text('Will owe you'), findsOneWidget);
      expect(find.text('2 people · ₹600 each'), findsOneWidget);
      await _tap(tester, _howRow('Paid by you · split equally'));
      await showWays(tester);
      await _tap(tester, find.byKey(ValueKey('split-how-payer-$rohanId')));
      await _tap(tester, find.byKey(const ValueKey('split-how-done')));
      // Rohan paid: he is the paid-the-bill row and you owe him.
      expect(find.text('Paid the bill'), findsOneWidget);
      expect(find.text('Owes Rohan Mehta'), findsOneWidget);
      expect(find.text('Will owe you'), findsNothing);
      expect(find.text('You owe ₹600'), findsOneWidget);
      expect(find.textContaining('get back'), findsNothing);
    });

    shellTest('the how step names a mismatch in the unit of its tab', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Rohan Mehta'));
      await _exact(tester, {'me': '600', rohanId: '300'});
      expect(find.text('₹100 left'), findsOneWidget);
    });

    shellTest('me has one orb colour on the page and in the how step', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Rohan Mehta'));
      Iterable<String?> meHues() => tester
          .widgetList<PersonOrb>(find.byType(PersonOrb))
          .where((o) => o.id == 'me')
          .map((o) => o.hue);
      final onPage = meHues().toSet();
      await _tap(tester, _howRow('Paid by you · split equally'));
      expect(meHues().toSet(), onPage);
      expect(onPage.single, isNotNull);
    });

    shellTest('an exact split saves as the old custom mode did', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, _chip('Rohan Mehta'));
      await _exact(tester, {'me': '600', rohanId: '400'});
      // A new amount no longer adds up: the page says so and sends nothing.
      await _fill(tester, 'Amount (₹)', '900');
      expect(find.text('₹100 over'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(find.text('₹100 over'), findsOneWidget);
      expect(_posts(api), isEmpty);
      await _fill(tester, 'Amount (₹)', '1000');
      await _tap(tester, find.text('Save split'));
      expect(
        (_body(_posts(api).single)['shares']! as List).map(
          (s) => (s as Map)['paise'],
        ),
        [60000, 40000],
      );
    });

    shellTest('changing people keeps the split type', (tester) async {
      await openSplits(tester, _api(), location: '/split/new');
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _howRow('Paid by you · split equally'));
      await showWays(tester);
      await _tap(tester, _tab(2));
      await splitPadType(tester, 'me', '50');
      await splitPadType(tester, rohanId, '50');
      await tester.pumpAndSettle();
      await _tap(tester, find.byKey(const ValueKey('split-how-done')));
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _chip('Priya Nair'));
      expect(find.text('Paid by you · by percentages'), findsOneWidget);
    });

    shellTest('a person not on Fincy is marked and flagged as soon as picked', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '810');
      // Never offered in the row: only people on Fincy are.
      expect(_chip('Kabir Shah'), findsNothing);
      expect(find.textContaining('needs to join Fincy first'), findsNothing);
      await pickSaved(tester, 'Kabir Shah');
      expect(
        find.descendant(
          of: _chip('Kabir Shah'),
          matching: find.text('Not on Fincy yet'),
        ),
        findsOneWidget,
      );
      // No Save yet: the line and the Invite action are already there.
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(find.text('Invite'), findsOneWidget);
    });

    shellTest('a person not on Fincy blocks the split and nothing is saved', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '810');
      await pickSaved(tester, 'Kabir Shah');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(_posts(api), isEmpty);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect((saved as Map)['entries'], isEmpty);
      await _tap(tester, find.text('Invite'));
      expect(find.text('Invite to Fincy'), findsOneWidget);
    });
    shellTest('adding a person to an exact split gives them an empty share', (
      tester,
    ) async {
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _exact(tester, {'me': '50', rohanId: '50'});
      await pickSaved(tester, 'Kabir Shah');
      // 50 + 50 + 0 still adds up.
      expect(find.textContaining('left'), findsNothing);
      expect(find.textContaining('over'), findsNothing);
      expect(find.text('Kabir Shah'), findsWidgets);
    });
    shellTest('only a pending person is blocked, with no entry kept', (
      tester,
    ) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '100');
      await pickSaved(tester, 'Kabir Shah');
      await _exact(tester, {'me': '0', 'p-kabir': '100'});
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(_posts(api), isEmpty);
      final saved = jsonDecode(
        utf8.decode(keys.values['pending_people_$meId']!),
      );
      expect((saved as Map)['entries'], isEmpty);
    });
    shellTest('a mixed split is blocked before the server is asked', (
      tester,
    ) async {
      final api = _api(
        posts: const [
          FakeReply(402, {'error': 'split_limit'}),
        ],
      );
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await pickSaved(tester, 'Kabir Shah');
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsOneWidget,
      );
      expect(_posts(api), isEmpty);
      expect(api.count('POST', '/v1/splits/ticket'), 0);
      expect(find.byType(LimitPage), findsNothing);
      expect(
        tester.widget<PersonGridTile>(_chip('Kabir Shah')).selected,
        isTrue,
      );
    });
    shellTest('a person not on Fincy put in a group before is hidden when the '
        'group is picked', (tester) async {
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
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '1200');
      await _tap(tester, _group('Flat 302'));
      expect(_chip('Kabir Shah'), findsNothing);
      await _tap(tester, find.text('Save split'));
      final body = _body(_posts(api).single);
      expect(body['groupId'], flatId);
      // Three ways: 400 each, Kabir is not in it.
      expect(body['paise'], 120000);
      expect((body['shares']! as List), hasLength(3));
    });
    shellTest('picking a group clears individuals picked before and hides '
        'everyone but its members', (tester) async {
      final api = _api();
      final keys = await keysWithKabir(owes: 0);
      await openSplits(
        tester,
        api,
        location: '/split/new',
        keys: keys,
        cancelContacts: true,
      );
      await _fill(tester, 'Amount (₹)', '900');
      await pickSaved(tester, 'Kabir Shah');
      await _tap(tester, _group('Flat 302'));
      expect(_chip('Kabir Shah'), findsNothing);
      expect(find.byKey(const ValueKey('split-contacts')), findsNothing);
      for (final name in ['Rohan Mehta', 'Priya Nair']) {
        expect(tester.widget<PersonGridTile>(_chip(name)).selected, isTrue);
      }
      await _tap(tester, find.text('Save split'));
      expect(
        find.text('Kabir Shah needs to join Fincy first. Invite them.'),
        findsNothing,
      );
      final body = _body(_posts(api).single);
      expect(body['groupId'], flatId);
      expect(body['shares']! as List, hasLength(3));
    });
    shellTest('a group split sends the group and every member', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '900');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, _group('Flat 302'));
      expect(
        find.widgetWithText(PersonGridTile, 'Rohan Mehta'),
        findsOneWidget,
      );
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
      await _tap(tester, _group('Flat 302'));
      await _tap(tester, _group('Flat 302'));
      expect(
        tester.widget<PersonGridTile>(_chip('Rohan Mehta')).selected,
        isFalse,
      );
      // Free choice again: the way to the contacts is back.
      expect(find.byKey(const ValueKey('split-contacts')), findsOneWidget);
    });

    shellTest('a network error shows a message and can retry', (tester) async {
      final api = _api(
        posts: const [
          FakeReply(500, {'error': 'x'}),
          splitSaved,
        ],
      );
      await openSplits(tester, api, location: '/split/new');
      await _fill(tester, 'Amount (₹)', '100');
      await _tap(tester, _chip('Rohan Mehta'));
      await _tap(tester, find.text('Save split'));
      expect(find.text('Could not save the split. Try again.'), findsOneWidget);
      await _tap(tester, find.text('Save split'));
      expect(_posts(api), hasLength(2));
      await _tap(tester, find.byKey(const ValueKey('saved-done')));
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
      await _tap(tester, find.byKey(const ValueKey('txn-split')));
      // The drawer: the payment is in its header, the note shows as a row.
      final form = tester.widget<SplitForm>(find.byType(SplitForm));
      expect(form.host, SplitFormHost.sheet);
      expect(form.args.paise, isNotNull);
      expect(form.args.note, isNotEmpty);
      expect(form.args.txnId, 3);
    });

    shellTest('with no groups the group section is left out', (tester) async {
      await openSplits(tester, _api(), location: '/split/new');
      expect(find.byKey(const ValueKey('split-contacts')), findsOneWidget);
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

    shellTest('fits at 2.0 scale on a 320 phone, light, with the how step', (
      tester,
    ) async {
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        keys: await keysWithKabir(),
        cancelContacts: true,
        dark: false,
        textScale: 2,
        size: const Size(320, 568),
      );
      await _fill(tester, 'Amount (₹)', '1000');
      await pickSaved(tester, 'Kabir Shah');
      await _tap(tester, _howRow('Paid by you · split equally'));
      await showWays(tester);
      await _tap(tester, _tab(1));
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
            splitSaved,
          ],
        );
        await openSplits(tester, api, location: '/split/new');
        await _fill(tester, 'Amount (₹)', '100');
        await _tap(tester, _chip('Rohan Mehta'));
        await _tap(tester, find.text('Save split'));

        expect(find.byType(CountdownPage), findsOneWidget);
        expect(api.count('POST', '/v1/splits/ticket'), 1);
        expect(find.text('One moment'), findsOneWidget);
        expect(find.bySemanticsLabel('10 seconds to go'), findsOneWidget);
        Finder digits(String t) => find.text(t);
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
        await tester.tap(find.byKey(const ValueKey('saved-done')));
        await tester.pumpAndSettle();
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
      await tester.tap(find.text('Skip the wait with Premium'));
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
      expect(find.text("You've used all 5 splits today"), findsOneWidget);
      expect(find.bySemanticsLabel('5 of 5 splits used today'), findsOneWidget);
      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();
      expect(find.byType(NewSplitPage), findsOneWidget);
      expect(api.count('POST', '/v1/splits/ticket'), 0);
    });

    shellTest('Go unlimited on the block screen opens the paywall route', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/split/limit');
      await tester.tap(find.text('See Premium'));
      await tester.pumpAndSettle();
      expect(find.byType(LimitPage), findsNothing);
    });

    shellTest('the block screen leaves once Premium is active', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/split/new',
        overrides: [
          entitlementProvider.overrideWith(
            (ref) => Entitlement(premium: ref.watch(_bought)),
          ),
        ],
      );
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).push(Routes.splitLimit);
      await tester.pumpAndSettle();
      expect(find.byType(LimitPage), findsOneWidget);
      ProviderScope.containerOf(
        tester.element(find.byType(LimitPage)),
      ).read(_bought.notifier).state = true;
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
