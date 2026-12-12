import 'dart:async';

import 'package:fincy/app/theme/tokens.dart';
import 'package:fincy/features/splits/countdown_page.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:fincy/features/splits/new_group_page.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_page.dart';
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
      expect(find.text('You owe'), findsNWidgets(2));
      expect(find.text('+₹1,240', findRichText: true), findsWidgets);
      expect(find.text('Flat 302'), findsOneWidget);
      expect(find.text('3 people'), findsOneWidget);
      expect(find.text('Rohan Mehta'), findsOneWidget);
      expect(find.text('Priya Nair'), findsOneWidget);
      expect(find.text('Owes you'), findsOneWidget);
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
      expect(find.text('Kabir Shah'), findsOneWidget);
      expect(find.text('Not on Fincy yet'), findsOneWidget);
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

    shellTest('opens a pending person', (tester) async {
      await openSplits(tester, splitsApi(), keys: await keysWithKabir());
      await tester.tap(find.text('Kabir Shah'));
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

    shellTest('New group sits at the end of the Groups header; sections keep '
        'one rhythm', (tester) async {
      await openSplits(tester, splitsApi());
      final action = tester.getRect(find.text('New group'));
      final summary = tester.getRect(find.text('Owed to you').first);
      expect(action.right, closeTo(390 - Space.screen, 1));
      // Title to card the same under both headers.
      final groups = tester.getRect(find.text('Groups'));
      final flat = tester.getRect(find.text('Flat 302'));
      final people = tester.getRect(find.text('People'));
      final rohan = tester.getRect(find.text('Rohan Mehta'));
      expect(
        (flat.top - groups.bottom) - (rohan.top - people.bottom),
        closeTo(0, Space.s4),
      );
      expect(summary.top, lessThan(groups.top));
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
      expect(find.text('No splits yet'), findsOneWidget);
      // Nothing to get back or owe: plain ₹0, no + or − sign.
      expect(find.text('₹0', findRichText: true), findsNWidgets(2));
      expect(find.text('+₹0', findRichText: true), findsNothing);
      expect(find.text('−₹0', findRichText: true), findsNothing);
      // No groups: a line and one outline New group button, and no header
      // action beside the title (#183).
      expect(
        find.text('Make a group for trips, flats or anything you share.'),
        findsOneWidget,
      );
      expect(find.text('New group'), findsOneWidget);
      final newGroup = tester.widget<FincyButton>(
        find.byKey(const ValueKey('groups-empty-new')),
      );
      expect(newGroup.kind, FincyButtonKind.outline);
      expect(find.text('Join a group'), findsNothing);
      await tester.tap(find.text('New group'));
      await tester.pumpAndSettle();
      expect(find.byType(NewGroupPage), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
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
      await tester.tap(find.text('Rohan Mehta'));
      await tester.pumpAndSettle();
      expect(find.byType(PersonPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('splits-back')));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('New split'));
      await tester.pumpAndSettle();
      expect(find.byType(SplitForm), findsOneWidget);
      expect(find.byType(CountdownPage), findsNothing);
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
