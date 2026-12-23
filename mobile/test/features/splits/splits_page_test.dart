import 'dart:async';

import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/splits/countdown_page.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/features/splits/splits_models.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

void main() {
  group('Splits tab', () {
    shellTest('shows the summary, groups and people from the server', (
      tester,
    ) async {
      await openSplits(tester, splitsApi());
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(find.text('Owed to you'), findsOneWidget);
      expect(find.text('You owe'), findsOneWidget);
      expect(find.text('+₹1,240', findRichText: true), findsWidgets);
      expect(find.text('Flat 302'), findsOneWidget);
      expect(find.text('3 people'), findsOneWidget);
      // People are on the Overview tab, not under the groups.
      expect(find.text('Rohan Mehta owes you ₹1,240'), findsNothing);
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Rohan Mehta owes you ₹1,240'), findsOneWidget);
      expect(find.text('You owe Priya Nair ₹350'), findsOneWidget);
    });

    shellTest('group rows show what you get back in the group', (tester) async {
      final parts = [
        {
          'userId': rohanId,
          'name': 'Rohan Mehta',
          'orbHue': 'cyan',
          'netPaise': 82000,
          'parts': [
            {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': 56000},
            {'groupId': null, 'groupName': null, 'netPaise': 26000},
          ],
        },
        {
          'userId': priyaId,
          'name': 'Priya Nair',
          'orbHue': 'azure',
          'netPaise': -12000,
          'parts': [
            {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': -12000},
          ],
        },
      ];
      await openSplits(tester, splitsApi(breakdown: parts));
      expect(find.text('You get back ₹440'), findsOneWidget);
    });

    shellTest('group balance: you owe', (tester) async {
      await openSplits(
        tester,
        splitsApi(
          breakdown: [
            {
              'userId': rohanId,
              'name': 'Rohan Mehta',
              'orbHue': 'cyan',
              'netPaise': -35050,
              'parts': [
                {
                  'groupId': flatId,
                  'groupName': 'Flat 302',
                  'netPaise': -35050,
                },
              ],
            },
          ],
        ),
      );
      expect(find.text('You owe ₹350.50'), findsOneWidget);
    });

    shellTest('group balance is Settled at zero', (tester) async {
      await openSplits(tester, splitsApi(breakdown: []));
      expect(find.text('Settled'), findsOneWidget);
    });

    shellTest('no group balance while the breakdown fails (#95)', (
      tester,
    ) async {
      final api = splitsApi()
        ..on('GET', '/v1/balances/breakdown', (_) => const FakeReply(500, {}));
      await openSplits(tester, api);
      expect(find.text('Flat 302'), findsOneWidget);
      expect(find.textContaining('You get back'), findsNothing);
      expect(find.text('Settled'), findsNothing);
    });

    shellTest('opening Splits saves the copy the popup draws from', (
      tester,
    ) async {
      final keys = await openSplits(tester, splitsApi());
      final saved = (await SplitSnapshotStore(keys, meId).read())!;
      expect(saved.groups.single.name, 'Flat 302');
      expect(saved.people.map((m) => m.name), ['Rohan Mehta', 'Priya Nair']);
    });

    shellTest('a person not on Fincy shows as pending and counts', (
      tester,
    ) async {
      final api = splitsApi();
      await openSplits(tester, api, keys: await keysWithKabir());
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Kabir Shah owes you ₹810'), findsOneWidget);
      expect(find.text('Only on your phone · +₹810'), findsOneWidget);
      expect(find.text('+₹2,050', findRichText: true), findsOneWidget);
      // Nothing about them was sent to the server.
      expect(api.requests.where((r) => r.method != 'GET'), isEmpty);
      expect(
        api.requests.any(
          (r) => r.path.contains('Kabir') || '${r.body}'.contains('9811111111'),
        ),
        isFalse,
      );
    });

    shellTest('a settled person kept on the phone has no Overview row', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), keys: await keysWithKabir(owes: 0));
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Kabir Shah'), findsNothing);
    });

    shellTest('an amount with paise reads in full on an Overview row', (
      tester,
    ) async {
      await openSplits(
        tester,
        splitsApi(),
        keys: await keysWithKabir(owes: 81050),
      );
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      expect(find.text('Kabir Shah owes you ₹810.50'), findsOneWidget);
    });

    shellTest('opens a pending person', (tester) async {
      await openSplits(tester, splitsApi(), keys: await keysWithKabir());
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kabir Shah owes you ₹810'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
    });

    shellTest('back from a screen opened directly goes to the tab', (
      tester,
    ) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      await tester.tap(find.byKey(const ValueKey('splits-back')));
      await tester.pumpAndSettle();
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('New group is a small action at the end, below the summary and '
        'the tabs, with no second Groups heading', (tester) async {
      await openSplits(tester, splitsApi());
      // Only the control says Groups.
      expect(find.text('Groups'), findsOneWidget);
      final action = tester.getRect(find.text('New group'));
      final summary = tester.getRect(find.text('Owed to you').first);
      expect(action.right, lessThanOrEqualTo(390 - Space.screen));
      final tabs = tester.getRect(find.byKey(const ValueKey('splits-tab-0')));
      expect(summary.top, lessThan(tabs.top));
      expect(tabs.bottom, lessThan(action.top));
      await tester.tap(find.text('New group'));
      await tester.pumpAndSettle();
      expect(find.byType(NewGroupPage), findsOneWidget);
    });

    shellTest('the error state centres above the nav bar', (tester) async {
      await openSplits(
        tester,
        FakeApi()
          ..on('GET', '/v1/me', (_) => const FakeReply(200, {'id': meId}))
          ..on('GET', '/v1/groups', (_) => const FakeReply(500, {}))
          ..on('GET', '/v1/balances', (_) => const FakeReply(500, {})),
      );
      final title = tester.getRect(find.text("Can't reach Fincy"));
      // Above the middle of the screen: the floating nav bar is taken out.
      expect(title.center.dy, lessThan(844 / 2));
    });

    shellTest('shows the empty state with a way to start', (tester) async {
      await openSplits(tester, splitsApi(groups: [], balances: []));
      expect(find.text('Nothing to settle'), findsOneWidget);
      // Nothing to get back or owe: plain ₹0, no + or − sign.
      expect(find.text('₹0', findRichText: true), findsNWidgets(3));
      expect(find.text('+₹0', findRichText: true), findsNothing);
      expect(find.text('−₹0', findRichText: true), findsNothing);
      // No groups: a line and one outline New group button, and no header
      // action beside the title (#183).
      expect(
        find.text('Make a group for trips, flats or anything you share.'),
        findsOneWidget,
      );
      expect(find.text('New group'), findsOneWidget);
      expect(find.text('Groups'), findsOneWidget);
      final newGroup = tester.widget<FincyButton>(
        find.byKey(const ValueKey('groups-empty-new')),
      );
      expect(newGroup.kind, FincyButtonKind.outline);
      expect(find.text('Join a group'), findsNothing);
      await tester.ensureVisible(find.text('New group'));
      await tester.tap(find.text('New group'));
      await tester.pumpAndSettle();
      expect(find.byType(NewGroupPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Split a bill'));
      await tester.tap(find.text('Split a bill'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
    });

    shellTest('shows the error state and retries', (tester) async {
      final api = splitsApi()
        ..reply('GET', '/v1/balances', const [
          FakeReply(500, {'error': 'x'}),
          FakeReply(200, []),
        ]);
      await openSplits(tester, api);
      expect(find.byType(UnreachableState), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(UnreachableState), findsNothing);
      expect(find.text('Flat 302'), findsOneWidget);
    });

    shellTest('shows loading while the server answers', (tester) async {
      final api = splitsApi();
      final release = Completer<void>();
      api.gate = release.future;
      await openSplits(tester, api);
      expect(find.byType(LoadingState), findsOneWidget);
      release.complete();
      await tester.pumpAndSettle();
      expect(find.text('Flat 302'), findsOneWidget);
    });

    shellTest('opens a group, a person, and the new-split screen', (
      tester,
    ) async {
      await openSplits(tester, splitsApi());
      await tester.tap(find.text('Flat 302'));
      await tester.pumpAndSettle();
      expect(find.byType(GroupPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('splits-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Overview'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rohan Mehta owes you ₹1,240'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('splits-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('New split'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
      expect(find.byType(CountdownPage), findsNothing);
    });

    group('Overview tab', () {
      final parts = [
        {
          'userId': rohanId,
          'name': 'Rohan Mehta',
          'orbHue': 'cyan',
          'netPaise': 82000,
          'parts': [
            {'groupId': flatId, 'groupName': 'Flat 302', 'netPaise': 56000},
            {'groupId': null, 'groupName': null, 'netPaise': 26050},
          ],
        },
        {
          'userId': priyaId,
          'name': 'Priya Nair',
          'orbHue': 'azure',
          'netPaise': -42000,
          'parts': [
            {'groupId': null, 'groupName': null, 'netPaise': -42000},
          ],
        },
      ];

      Future<void> overview(WidgetTester tester) async {
        await tester.ensureVisible(find.text('Overview'));
        await tester.tap(find.text('Overview'));
        await tester.pumpAndSettle();
      }

      shellTest('Groups is the default and the tabs switch', (tester) async {
        await openSplits(tester, splitsApi(breakdown: parts));
        expect(find.text('3 people'), findsOneWidget);
        expect(find.text('Rohan Mehta owes you ₹820'), findsNothing);
        await overview(tester);
        expect(find.text('Rohan Mehta owes you ₹820'), findsOneWidget);
        expect(find.text('3 people'), findsNothing);
        await tester.tap(find.byKey(const ValueKey('splits-tab-0')));
        await tester.pumpAndSettle();
        expect(find.text('3 people'), findsOneWidget);
        expect(find.text('Rohan Mehta owes you ₹820'), findsNothing);
      });

      shellTest('rows show the net and the breakdown, largest first', (
        tester,
      ) async {
        await openSplits(tester, splitsApi(breakdown: parts));
        await overview(tester);
        expect(find.text('You owe Priya Nair ₹420'), findsOneWidget);
        expect(find.text('Flat 302 · +₹560'), findsOneWidget);
        expect(find.text('Just you two · +₹260.50'), findsOneWidget);
        expect(find.text('Just you two · −₹420'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Rohan Mehta owes you ₹820')).dy,
          lessThan(tester.getTopLeft(find.text('You owe Priya Nair ₹420')).dy),
        );
      });

      shellTest('a deleted group and a settled person read plainly', (
        tester,
      ) async {
        await openSplits(
          tester,
          splitsApi(
            breakdown: [
              {
                'userId': rohanId,
                'name': 'Rohan Mehta',
                'orbHue': 'cyan',
                'netPaise': 0,
                'parts': [
                  {'groupId': flatId, 'groupName': null, 'netPaise': 100},
                  {'groupId': null, 'groupName': null, 'netPaise': -100},
                ],
              },
            ],
          ),
        );
        await overview(tester);
        expect(
          find.text('Balances with Rohan Mehta cancel out.'),
          findsOneWidget,
        );
        expect(find.text('Deleted group · +₹1'), findsOneWidget);
      });

      shellTest('a phone-only person is one row, "Only on your phone"', (
        tester,
      ) async {
        await openSplits(
          tester,
          splitsApi(breakdown: parts),
          keys: await keysWithKabir(),
        );
        await overview(tester);
        expect(find.text('Kabir Shah owes you ₹810'), findsOneWidget);
        expect(find.text('Only on your phone · +₹810'), findsOneWidget);
        expect(find.text('Not on Fincy yet'), findsNothing);
        await tester.tap(find.text('Kabir Shah owes you ₹810'));
        await tester.pumpAndSettle();
        expect(find.byType(PersonPage), findsOneWidget);
      });

      shellTest('tapping a row opens that person', (tester) async {
        await openSplits(tester, splitsApi(breakdown: parts));
        await overview(tester);
        await tester.tap(find.text('Rohan Mehta owes you ₹820'));
        await tester.pumpAndSettle();
        expect(find.byType(PersonPage), findsOneWidget);
      });

      shellTest('empty: a line, no rows', (tester) async {
        await openSplits(
          tester,
          splitsApi(groups: [], balances: [], breakdown: []),
        );
        await overview(tester);
        expect(
          find.text(
            'No one owes anything yet. Split a bill and it shows here.',
          ),
          findsOneWidget,
        );
        expect(find.text('Nothing to settle'), findsNothing);
      });

      shellTest('a failed breakdown shows no figures and retries (#95)', (
        tester,
      ) async {
        final api = splitsApi(breakdown: parts)
          ..reply('GET', '/v1/balances/breakdown', [
            const FakeReply(500, {'error': 'x'}),
            FakeReply(200, parts),
          ]);
        await openSplits(tester, api);
        await overview(tester);
        expect(find.byType(UnreachableState), findsOneWidget);
        expect(find.text('Rohan Mehta owes you ₹820'), findsNothing);
        await tester.ensureVisible(find.text('Try again'));
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(find.byType(UnreachableState), findsNothing);
        expect(find.text('Rohan Mehta owes you ₹820'), findsOneWidget);
      });

      shellTest('while it loads: a line, not a figure', (tester) async {
        final release = Completer<List<BalanceBreakdown>>();
        await openSplits(
          tester,
          splitsApi(),
          overrides: [
            balanceBreakdownProvider.overrideWith((_) => release.future),
          ],
        );
        await overview(tester);
        expect(find.text('Loading your splits'), findsOneWidget);
        expect(find.text('Rohan Mehta owes you ₹820'), findsNothing);
        release.complete([
          const BalanceBreakdown(
            userId: rohanId,
            name: 'Rohan Mehta',
            orbHue: 'cyan',
            netPaise: 82000,
            parts: [BalancePart(netPaise: 82000)],
          ),
        ]);
        await tester.pumpAndSettle();
        expect(find.text('Rohan Mehta owes you ₹820'), findsOneWidget);
      });

      for (final (dark, scale, size) in [
        (false, 1.0, const Size(390, 844)),
        (true, 2.0, const Size(320, 568)),
      ]) {
        shellTest('fits at scale $scale on ${size.width} wide', (tester) async {
          await openSplits(
            tester,
            splitsApi(breakdown: parts),
            keys: await keysWithKabir(),
            dark: dark,
            textScale: scale,
            size: size,
          );
          await overview(tester);
          expect(tester.takeException(), isNull);
          expect(find.text('Rohan Mehta owes you ₹820'), findsOneWidget);
        });
      }
    });

    for (final (dark, scale, size) in [
      (false, 1.0, const Size(390, 844)),
      (true, 2.0, const Size(320, 568)),
    ]) {
      shellTest('fits at scale $scale on ${size.width} wide (dark: $dark)', (
        tester,
      ) async {
        await openSplits(
          tester,
          splitsApi(),
          keys: await keysWithKabir(),
          dark: dark,
          textScale: scale,
          size: size,
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Flat 302'), findsOneWidget);
      });
    }
  });
}
