import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/calendar/day_payments.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/today/today_page.dart';
import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/entries.dart';
import '../../support/fake_api.dart';
import '../../support/list_search_checks.dart';
import '../../support/profile_harness.dart';
import '../../support/pump_fincy.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';
import '../today/today_harness.dart';

const _field = ValueKey('list-search');
const _none = ValueKey('list-search-none');

const _names = [
  'Asha',
  'Bina',
  'Chetan',
  'Deepak',
  'Esha',
  'Farah',
  'Gopal',
  'Hema',
  'Ishan',
];

String _id(int i) =>
    '00000000-0000-4000-8000-${(100 + i).toString().padLeft(12, '0')}';

List<Object?> _balances() => [
  for (final (i, name) in _names.indexed)
    balance(_id(i), name, (i + 1) * 10000),
];

List<Object?> _groups(int count) => [
  for (var i = 1; i <= count; i++)
    {
      'id': i == 1 ? flatId : _id(50 + i),
      'name': 'Trip $i',
      'createdAt': '2026-12-01T00:00:00.000Z',
      'memberCount': 3,
    },
];

Map<String, Object?> _detail() => {
  ...groupDetail(),
  'members': [
    {'userId': meId, 'name': 'Aarav', 'orbHue': 'violet'},
    for (final (i, name) in _names.indexed)
      {'userId': _id(i), 'name': name, 'orbHue': 'cyan'},
  ],
  'balances': _balances(),
};

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  shellTest('Splits tab searches the group cards and the people', (
    tester,
  ) async {
    await openSplits(tester, splitsApi(groups: _groups(8)));
    await expectSearches(
      tester,
      'trip 5',
      kept: find.text('Trip 5'),
      gone: find.text('Trip 4'),
    );
    await searchList(tester, 'priya');
    expect(balanceRow('You owe Priya Nair ₹350'), findsOneWidget);
    expect(find.text('Groups'), findsNothing);
  });

  shellTest('a short Splits tab has no search', (tester) async {
    await openSplits(tester, splitsApi());
    expect(find.byKey(_field), findsNothing);
  });

  shellTest('the overview searches people, then groups', (tester) async {
    await openSplits(
      tester,
      splitsApi(
        balances: _balances(),
        groups: _groups(8),
        breakdown: [
          {
            ...balance(_id(0), 'Asha', 10000),
            'parts': [
              {'groupId': flatId, 'groupName': 'Trip 1', 'netPaise': 10000},
            ],
          },
          ..._balances().skip(1),
        ],
      ),
      location: '/splits/overview',
    );
    await expectSearches(
      tester,
      'chetan',
      kept: find.text('Chetan'),
      gone: find.text('Deepak'),
    );
    await _tap(tester, find.byKey(const ValueKey('splits-tab-1')));
    await expectSearches(
      tester,
      'trip 7',
      kept: find.text('Trip 7'),
      gone: find.text('Trip 2'),
    );
    // A group is also found by who owes in it.
    await searchList(tester, 'asha');
    expect(find.text('Trip 1'), findsOneWidget);
    expect(find.text('Trip 7'), findsNothing);
  });

  shellTest('a short overview has no search', (tester) async {
    await openSplits(tester, splitsApi(), location: '/splits/overview');
    expect(find.byKey(_field), findsNothing);
  });

  shellTest('history with someone on this phone is searched', (tester) async {
    final keys = await keysWithKabir();
    await PendingStore(keys, meId).write(
      PendingState(
        members: const [
          PendingMember(
            id: 'p-kabir',
            name: 'Kabir Shah',
            phone: '+919811111111',
          ),
        ],
        entries: [
          for (var i = 1; i <= 8; i++)
            PendingEntry(
              memberId: 'p-kabir',
              paise: i * 100,
              note: 'Snack $i',
              at: DateTime.utc(2026, 12, i),
            ),
        ],
      ),
    );
    await openSplits(
      tester,
      splitsApi(),
      keys: keys,
      location: '/person/p-kabir',
    );
    await expectSearches(
      tester,
      'snack 3',
      kept: find.text('Snack 3'),
      gone: find.text('Snack 4'),
    );
  });

  shellTest('history with a Fincy user searches all that is loaded', (
    tester,
  ) async {
    final api = splitsApi()
      ..on(
        'GET',
        '/v1/splits',
        (_) => FakeReply(200, {
          'items': [
            for (var i = 8; i >= 1; i--)
              {
                ...expense(id: 'e$i', note: 'Bill $i', paise: i * 1000),
                'occurredOn': '2026-12-0$i',
              },
          ],
          'nextBefore': null,
        }),
      )
      ..reply('GET', '/v1/settlements', [
        FakeReply(200, {
          'items': [settlementJson(occurredOn: '2026-12-03', note: 'by hand')],
          'nextBefore': 'c1',
        }),
        const FakeReply(500, {}),
      ]);
    await openSplits(tester, api, location: '/person/$rohanId');
    // Older than what is held back until the next page is read.
    expect(find.text('Bill 1'), findsNothing);
    await searchList(tester, 'bill 1');
    expect(find.text('Bill 1'), findsOneWidget);
    expect(find.text('Bill 4'), findsNothing);
    await searchList(tester, 'by hand');
    expect(find.byKey(const ValueKey('settle-row-st1')), findsOneWidget);
    expect(find.text('Bill 4'), findsNothing);
    await searchList(tester, 'zzz');
    expect(find.byKey(_none), findsOneWidget);
  });

  shellTest('a short history has no search', (tester) async {
    await openSplits(tester, splitsApi(), location: '/person/$rohanId');
    expect(find.byKey(_field), findsNothing);
  });

  shellTest('the group balances sheet is searched', (tester) async {
    await openSplits(
      tester,
      splitsApi(detail: _detail()),
      location: '/group/$flatId',
    );
    await _tap(tester, find.byKey(const ValueKey('group-balances')));
    await expectSearches(
      tester,
      'esha',
      kept: find.text('Esha'),
      gone: find.text('Farah'),
    );
  });

  shellTest('group settings searches members and invites', (tester) async {
    await openSplits(
      tester,
      splitsApi(
        detail: {
          ..._detail(),
          'pendingInvites': [
            {'inviteId': 'i1', 'userId': _id(90), 'name': 'Zoya'},
          ],
        },
      ),
      location: '/group/$flatId',
    );
    await _tap(tester, find.byTooltip('Group settings'));
    await expectSearches(
      tester,
      'zoya',
      kept: find.text('Zoya'),
      gone: find.bySemanticsLabel(RegExp('Remove Farah')),
    );
  });

  for (final (count, dialog) in [(3, false), (8, true)]) {
    shellTest('$count invites: search $dialog', (tester) async {
      final api = splitsApi()
        ..on(
          'GET',
          '/v1/invites',
          (_) => FakeReply(200, {
            'incoming': [
              for (var i = 0; i < count; i++)
                {
                  'id': 'in$i',
                  // The first is from a person, for no group.
                  if (i > 0) 'groupId': flatId,
                  if (i > 0) 'groupName': 'Trip ${i + 1}',
                  'inviter': {'userId': rohanId, 'name': 'Rohan Mehta'},
                  'invitee': {'userId': meId, 'name': 'Aarav'},
                  'status': 'pending',
                  'createdAt': '2026-12-12T10:00:00.000Z',
                },
            ],
            'outgoing': <Object?>[],
          }),
        );
      await openSplits(tester, api, location: '/splits/invites');
      if (!dialog) {
        expect(find.byKey(_field), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'trip 5',
        kept: find.byKey(const ValueKey('invite-in4')),
        gone: find.byKey(const ValueKey('invite-in0')),
      );
    });
  }

  for (final count in [3, 9]) {
    testWidgets('a day with $count payments', (tester) async {
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9, 12)),
            ledgerOf([
              for (var i = 1; i <= count; i++)
                entry(
                  id: i,
                  paise: i * 1100,
                  counterparty: 'Shop $i',
                  note: i == 2 ? 'birthday' : null,
                  at: DateTime.utc(2026, 12, 9, 4, i),
                ),
            ]),
          ],
          child: const Scaffold(
            body: SingleChildScrollView(
              child: DayPayments(month: (year: 2026, month: 12), day: 9),
            ),
          ),
        ),
      );
      if (count < 8) {
        expect(find.byKey(_field), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'birthday',
        kept: find.byKey(const ValueKey('day-2')),
        gone: find.byKey(const ValueKey('day-3')),
      );
      await searchList(tester, '₹33');
      expect(find.byKey(const ValueKey('day-3')), findsOneWidget);
    });
  }

  for (final count in [2, 8]) {
    shellTest('Today with $count sorted payments and one asked', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: [noGuess()]);
      await tester.runAsync(() async {
        for (var i = 1; i <= count; i++) {
          await engine.addManualExpense(
            amount: Paise(i * 1000),
            occurredAt: DateTime.utc(2026, 12, 10, 4, i),
            label: 'Stall $i',
          );
        }
      });
      await mountToday(
        tester,
        const TodayPage(),
        engine: engine,
        scroll: false,
        size: const Size(390, 2400),
      );
      if (count < 7) {
        expect(find.byKey(_field), findsNothing);
        return;
      }
      await expectSearches(
        tester,
        'stall 5',
        kept: find.textContaining('Stall 5'),
        gone: find.textContaining('Stall 4'),
      );
    });
  }

  shellTest('Settings rows are searched by title', (tester) async {
    final rig = ProfileRig(FakeApi());
    final engine = await openEngine(tester);
    await rig.pump(
      tester,
      engine,
      location: '/settings',
      overrides: [appVersionProvider.overrideWithValue('1.0.0')],
    );
    await expectSearches(
      tester,
      'appearance',
      kept: find.text('Appearance'),
      gone: find.text('About'),
    );
  });
}
