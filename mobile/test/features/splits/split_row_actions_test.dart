import 'package:fincy/features/splits/pending_people.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _one = '/v1/splits/e1';
const _title = 'Delete "BESCOM electricity" ₹3,240?';

FakeApi _api({int status = 204}) =>
    splitsApi()..on('DELETE', _one, (_) => FakeReply(status, null));

Future<void> _swipe(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.drag(find.text(text), const Offset(-300, 0));
  await tester.pumpAndSettle();
}

Future<void> _hold(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.longPress(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  group('group page rows', () {
    shellTest('swipe, confirm: the split is deleted and its row goes', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await _swipe(tester, 'BESCOM electricity');
      expect(find.text(_title), findsOneWidget);
      await _tapText(tester, 'Delete');
      expect(api.count('DELETE', _one), 1);
      expect(find.text('BESCOM electricity'), findsNothing);
    });

    shellTest('cancel keeps the split', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await _swipe(tester, 'BESCOM electricity');
      await _tapText(tester, 'Cancel');
      expect(api.count('DELETE', _one), 0);
      expect(find.text('BESCOM electricity'), findsOneWidget);
    });

    shellTest('long-press offers Edit and Delete; Delete asks first', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await _hold(tester, 'BESCOM electricity');
      // The menu is titled with the split's note and amount.
      expect(find.text('BESCOM electricity · ₹3,240'), findsOneWidget);
      expect(find.byKey(const ValueKey('split-row-edit')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('split-row-delete')));
      await tester.pumpAndSettle();
      expect(find.text(_title), findsOneWidget);
      expect(api.count('DELETE', _one), 0);
      await _tapText(tester, 'Delete');
      expect(api.count('DELETE', _one), 1);
      expect(find.text('BESCOM electricity'), findsNothing);
    });

    shellTest('long-press, Edit opens the drawer on that split', (
      tester,
    ) async {
      await openSplits(tester, _api(), location: '/group/$flatId');
      await _hold(tester, 'BESCOM electricity');
      await tester.tap(find.byKey(const ValueKey('split-row-edit')));
      await tester.pumpAndSettle();
      expect(find.text('Edit split'), findsOneWidget);
      // Nothing changed: saving closes the drawer and reads the lists again.
      await tester.tap(find.text('Save split'));
      await tester.pumpAndSettle();
      expect(find.text('Edit split'), findsNothing);
    });

    shellTest('a refused delete says so and reads the lists again', (
      tester,
    ) async {
      final api = _api(status: 404);
      await openSplits(tester, api, location: '/group/$flatId');
      final reads = api.count('GET', '/v1/groups/$flatId');
      await _swipe(tester, 'BESCOM electricity');
      await _tapText(tester, 'Delete');
      expect(find.textContaining('Could not delete'), findsOneWidget);
      expect(api.count('GET', '/v1/groups/$flatId'), greaterThan(reads));
    });
  });

  group('person page splits with a Fincy person', () {
    FakeApi personApi() => splitsApi()
      ..on(
        'GET',
        '/v1/splits',
        (_) => FakeReply(200, {
          'items': [expense(id: 'a0', note: 'With Rohan')],
          'nextBefore': null,
        }),
      )
      ..on('DELETE', '/v1/splits/a0', (_) => FakeReply(204, null));

    shellTest('swipe, confirm: the split is deleted and its row goes', (
      tester,
    ) async {
      final api = personApi();
      await openSplits(tester, api, location: '/person/$rohanId');
      await _swipe(tester, 'With Rohan');
      await _tapText(tester, 'Delete');
      expect(api.count('DELETE', '/v1/splits/a0'), 1);
      expect(find.text('With Rohan'), findsNothing);
    });

    shellTest('long-press, Edit opens the drawer on that split', (
      tester,
    ) async {
      await openSplits(tester, personApi(), location: '/person/$rohanId');
      await _hold(tester, 'With Rohan');
      await tester.tap(find.byKey(const ValueKey('split-row-edit')));
      await tester.pumpAndSettle();
      expect(find.text('Edit split'), findsOneWidget);
    });

    shellTest('the screen reader Delete action asks first', (tester) async {
      final handle = tester.ensureSemantics();
      final api = personApi();
      await openSplits(tester, api, location: '/person/$rohanId');
      await tester.ensureVisible(find.text('With Rohan'));
      await tester.pumpAndSettle();
      final id = CustomSemanticsAction.getIdentifier(
        const CustomSemanticsAction(label: 'Delete'),
      );
      final node = find.semantics.byPredicate(
        (n) =>
            n.getSemanticsData().customSemanticsActionIds?.contains(id) ??
            false,
      );
      tester.semantics.performAction(
        node.first,
        SemanticsAction.customAction,
        args: id,
      );
      await tester.pumpAndSettle();
      expect(find.text('Delete "With Rohan" ₹3,240?'), findsOneWidget);
      expect(api.count('DELETE', '/v1/splits/a0'), 0);
      handle.dispose();
    });
  });

  group('person page entries kept on this phone', () {
    shellTest('swipe, confirm: the entry goes and the amount owed updates', (
      tester,
    ) async {
      final keys = await keysWithKabir();
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: keys,
      );
      expect(find.text('+₹810', findRichText: true), findsWidgets);
      expect(find.text('Kabir Shah owes you ₹810'), findsNothing);
      await _swipe(tester, 'BESCOM electricity');
      expect(find.text('Delete "BESCOM electricity" ₹810?'), findsOneWidget);
      expect(find.text('It is removed from this phone only.'), findsOneWidget);
      await _tapText(tester, 'Delete');
      expect(find.text('BESCOM electricity'), findsNothing);
      expect(find.text('+₹810', findRichText: true), findsNothing);
      expect(find.text('You are settled up with Kabir Shah.'), findsOneWidget);
      final saved = await PendingStore(keys, meId).read();
      expect(saved.entries, isEmpty);
      expect(saved.members, hasLength(1));
    });

    shellTest('long-press has Delete but no Edit', (tester) async {
      await openSplits(
        tester,
        splitsApi(),
        location: '/person/p-kabir',
        keys: await keysWithKabir(),
      );
      await _hold(tester, 'BESCOM electricity');
      expect(find.byKey(const ValueKey('split-row-delete')), findsOneWidget);
      expect(find.byKey(const ValueKey('split-row-edit')), findsNothing);
    });
  });
}
