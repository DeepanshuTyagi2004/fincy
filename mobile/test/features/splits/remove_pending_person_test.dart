import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/person_page.dart';
import 'package:fincy/features/splits/splits_overview.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fincy/app/local_data.dart';

import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _row = 'Kabir Shah owes you ₹810';
const _title = 'Remove Kabir Shah?';
const _message =
    "Their 1 entry on this phone is deleted. This can't be undone.";

Future<MemoryKeyStore> _overview(WidgetTester tester) async {
  final keys = await keysWithKabir();
  await openSplits(tester, splitsApi(), keys: keys);
  await openOverview(tester);
  return keys;
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  group('remove a person kept on the phone', () {
    shellTest('swipe left, confirm: the person and entries are gone', (
      tester,
    ) async {
      final keys = await _overview(tester);
      expect(find.textContaining('₹2,050 coming in'), findsOneWidget);
      await tester.drag(balanceRow(_row), const Offset(-300, 0));
      await tester.pumpAndSettle();
      expect(find.text(_title), findsOneWidget);
      expect(find.text(_message), findsOneWidget);
      await _tapText(tester, 'Remove');
      expect(balanceRow(_row), findsNothing);
      // The owed total no longer counts them.
      expect(find.textContaining('₹1,240 coming in'), findsOneWidget);
      final saved = await PendingStore(keys, meId).read();
      expect(saved.members, isEmpty);
      expect(saved.entries, isEmpty);
    });

    shellTest('cancel keeps everything', (tester) async {
      final keys = await _overview(tester);
      await tester.drag(balanceRow(_row), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Cancel');
      expect(balanceRow(_row), findsOneWidget);
      final saved = await PendingStore(keys, meId).read();
      expect(saved.members, hasLength(1));
      expect(saved.entries, hasLength(1));
    });

    shellTest('long-press opens a menu with Invite and Remove', (tester) async {
      final keys = await _overview(tester);
      await tester.longPress(balanceRow(_row));
      await tester.pumpAndSettle();
      // The menu is titled with their name, over their row.
      expect(find.text('Kabir Shah'), findsNWidgets(2));
      expect(find.byKey(const ValueKey('overview-row-invite')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('overview-row-remove')));
      await tester.pumpAndSettle();
      expect(find.text(_title), findsOneWidget);
      await _tapText(tester, 'Remove');
      expect(balanceRow(_row), findsNothing);
      expect((await PendingStore(keys, meId).read()).members, isEmpty);
    });

    shellTest('Invite in the menu opens the invite sheet', (tester) async {
      await _overview(tester);
      await tester.longPress(balanceRow(_row));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('overview-row-invite')));
      await tester.pumpAndSettle();
      expect(find.text('Invite to Fincy'), findsWidgets);
    });

    shellTest('a Fincy person has no remove action', (tester) async {
      await openSplits(tester, splitsApi());
      await openOverview(tester);
      expect(find.byType(SplitsOverviewPage), findsOneWidget);
      await tester.longPress(balanceRow('Rohan Mehta owes you ₹1,240'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('overview-row-remove')), findsNothing);
    });

    shellTest('the person page action removes them and goes back', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        splitsApi(),
        keys: keys,
        location: '/person/p-kabir',
      );
      expect(find.byType(PersonPage), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('person-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('person-remove')));
      await tester.pumpAndSettle();
      expect(find.text(_title), findsOneWidget);
      await _tapText(tester, 'Remove');
      expect(find.byType(PersonPage), findsNothing);
      expect(find.byType(SplitsPage), findsOneWidget);
      final saved = await PendingStore(keys, meId).read();
      expect(saved.members, isEmpty);
      expect(saved.entries, isEmpty);
    });

    shellTest('cancel on the person page stays', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        keys: await keysWithKabir(),
        location: '/person/p-kabir',
      );
      await tester.tap(find.byKey(const ValueKey('person-more')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('person-remove')));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Cancel');
      expect(find.byType(PersonPage), findsOneWidget);
    });

    shellTest('a Fincy person page has no remove action', (tester) async {
      await openSplits(tester, splitsApi(), location: '/person/$rohanId');
      await tester.tap(find.byKey(const ValueKey('person-more')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('person-split')), findsOneWidget);
      expect(find.byKey(const ValueKey('person-remove')), findsNothing);
    });
  });

  group('what removal leaves', () {
    shellTest('others, their entries and group places stay', (tester) async {
      final keys = MemoryKeyStore()..values[dataOwnerKeyName] = meId.codeUnits;
      await PendingStore(keys, meId).write(
        PendingState(
          members: const [
            PendingMember(
              id: 'p-kabir',
              name: 'Kabir Shah',
              phone: '+919811111111',
            ),
            PendingMember(
              id: 'p-asha',
              name: 'Asha Rao',
              phone: '+919822222222',
            ),
          ],
          entries: [
            PendingEntry(
              memberId: 'p-kabir',
              paise: 81000,
              note: 'a',
              at: DateTime.utc(2026, 12, 5),
            ),
            PendingEntry(
              memberId: 'p-asha',
              paise: 5000,
              note: 'b',
              at: DateTime.utc(2026, 12, 6),
            ),
          ],
          groups: {
            flatId: ['p-kabir', 'p-asha'],
          },
        ),
      );
      await openSplits(tester, splitsApi(), keys: keys);
      await openOverview(tester);
      await tester.drag(balanceRow(_row), const Offset(-300, 0));
      await tester.pumpAndSettle();
      await _tapText(tester, 'Remove');
      final saved = await PendingStore(keys, meId).read();
      expect([for (final m in saved.members) m.id], ['p-asha']);
      expect([for (final e in saved.entries) e.memberId], ['p-asha']);
      expect(saved.groups[flatId], ['p-asha']);
      expect(balanceRow('Asha Rao owes you ₹50'), findsOneWidget);
    });
  });
}
