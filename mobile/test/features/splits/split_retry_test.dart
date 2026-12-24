import 'package:fincy/features/splits/person_grid.dart';
import 'package:fincy/features/splits/split_drawer.dart';
import 'package:fincy/features/splits/split_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/split_steps.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _lost = FakeReply(500, {'error': 'x'});

FakeApi _api(List<FakeReply> replies) =>
    splitsApi()..reply('POST', '/v1/splits', replies);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// A new drawer, filled and saved.
Future<void> _save(
  WidgetTester tester, {
  int paise = 120000,
  int? txnId,
  String person = 'Rohan Mehta',
}) async {
  showSplitDrawer(
    tester.element(find.byType(Scaffold).first),
    SplitNewArgs(paise: paise, txnId: txnId),
  );
  await tester.pumpAndSettle();
  await _tap(tester, find.widgetWithText(PersonGridTile, person));
  await splitToDetails(tester);
  await _tap(tester, find.text('Save split'));
}

/// Closes a drawer that is still open.
Future<void> _close(WidgetTester tester) async {
  if (find.byType(SplitForm).evaluate().isEmpty) return;
  Navigator.of(tester.element(find.byType(SplitForm))).pop();
  await tester.pumpAndSettle();
}

List<Object?> _ids(FakeApi api) => [
  for (final r in api.requests)
    if (r.method == 'POST' && r.path == '/v1/splits')
      (r.body! as Map<String, Object?>)['clientId'],
];

void main() {
  shellTest('a reopened form repeats the id until the server answers', (
    tester,
  ) async {
    final api = _api([_lost, _lost, splitSaved, splitSaved]);
    final keys = await openSplits(tester, api);
    await _save(tester);
    await _close(tester);
    await _save(tester);
    await _close(tester);
    // The app was killed in between: the id is on the device.
    await tester.pumpWidget(const SizedBox());
    await openSplits(tester, api, keys: keys);
    await _save(tester);
    // Saved: the same split again is a new one.
    await _save(tester);
    final ids = _ids(api);
    expect(ids[0], isNotNull);
    expect(ids[1], ids[0]);
    expect(ids[2], ids[0]);
    expect(ids[3], isNot(ids[0]));
  });

  shellTest('a different split never takes the unanswered id', (tester) async {
    final api = _api([_lost]);
    await openSplits(tester, api);
    await _save(tester);
    await _close(tester);
    await _save(tester, paise: 90000);
    await _close(tester);
    await _save(tester, person: 'Priya Nair');
    await _close(tester);
    await _save(tester, txnId: 7);
    expect(_ids(api).toSet(), hasLength(4));
  });

  shellTest('a reopened form that is then changed keeps the earlier id, so the '
      'server can say the earlier try was saved', (tester) async {
    final api = _api([
      _lost,
      _lost,
      const FakeReply(409, {'error': 'client_id_reused'}),
    ]);
    await openSplits(tester, api);
    await _save(tester);
    await _close(tester);
    await _save(tester);
    // The same open form, its note changed.
    await _tap(tester, find.byKey(const ValueKey('split-note-row')));
    await tester.enterText(
      find.byKey(const ValueKey('split-note-field')),
      'Dinner',
    );
    await _tap(tester, find.text('Save split'));
    expect(_ids(api).toSet(), hasLength(1));
    expect(
      find.text('Your earlier try was saved. These changes were not.'),
      findsOneWidget,
    );
    // Answered: the next form has its own.
    await _close(tester);
    await _save(tester);
    expect(_ids(api).toSet(), hasLength(2));
  });

  shellTest('an earlier try deleted since is saved again, not answered with '
      'the deleted split', (tester) async {
    final gone = FakeReply(201, {
      ...splitSaved.json! as Map<String, Object?>,
      'deleted': true,
    });
    final api = _api([_lost, gone, splitSaved]);
    await openSplits(tester, api);
    await _save(tester);
    await _close(tester);
    await _save(tester);
    final ids = _ids(api);
    expect(ids, hasLength(3));
    expect(ids[1], ids[0]);
    expect(ids[2], isNot(ids[0]));
    await tester.tap(find.byKey(const ValueKey('saved-done')));
    await tester.pumpAndSettle();
    expect(find.byType(SplitForm), findsNothing);
  });
}
