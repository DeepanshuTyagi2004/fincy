import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _left =
    'Nothing was changed: someone who left the group would owe money. '
    'Add them back to the group first.';
const _deleted =
    'Nothing was changed: the group is deleted, and someone in it would owe '
    'money.';

FakeReply _refusal([String code = 'left_member_owes']) =>
    FakeReply(409, {'error': code});

FakeApi _api({List<Object?> settlements = const []}) => splitsApi()
  ..on(
    'GET',
    '/v1/settlements',
    (_) => FakeReply(200, {'items': settlements, 'nextBefore': null}),
  )
  ..on('POST', '/v1/settlements', (_) => _refusal())
  ..on('DELETE', '/v1/settlements/st1', (_) => _refusal())
  ..on('PATCH', '/v1/splits/e1', (_) => _refusal())
  ..on('DELETE', '/v1/splits/e1', (_) => _refusal());

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row() => find.text('BESCOM electricity');

void main() {
  shellTest('a refused edit says why and keeps what was typed', (tester) async {
    final api = _api();
    await openSplits(tester, api, location: '/group/$flatId');
    await tester.ensureVisible(_row());
    await tester.pumpAndSettle();
    await tester.longPress(_row());
    await tester.pumpAndSettle();
    await _tap(tester, find.byKey(const ValueKey('split-row-edit')));
    await _tap(tester, find.byKey(const ValueKey('split-note-row')));
    await tester.enterText(
      find.byKey(const ValueKey('split-note-field')),
      'Power bill',
    );
    await _tap(tester, find.text('Save split'));
    expect(api.count('PATCH', '/v1/splits/e1'), 1);
    expect(find.text(_left), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Power bill'), findsOneWidget);
  });

  shellTest('a refused delete from a row says why', (tester) async {
    await openSplits(tester, _api(), location: '/group/$flatId');
    await tester.ensureVisible(_row());
    await tester.pumpAndSettle();
    await tester.drag(_row(), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Delete').last);
    expect(find.text(_left), findsOneWidget);
    expect(_row(), findsOneWidget);
  });

  shellTest('a refused delete from the split detail says why', (tester) async {
    final api = _api()
      ..on(
        'GET',
        '/v1/splits/e1',
        (_) => FakeReply(200, expense(note: 'BESCOM electricity')),
      );
    await openSplits(tester, api, location: '/group/$flatId');
    await _tap(tester, _row());
    await _tap(tester, find.byKey(const ValueKey('detail-delete')));
    await _tap(tester, find.text('Delete').last);
    expect(api.count('DELETE', '/v1/splits/e1'), 1);
    expect(find.text(_left), findsOneWidget);
  });

  for (final (code, message) in const [
    ('left_member_owes', _left),
    ('deleted_group_owes', _deleted),
  ]) {
    shellTest('a refused settle-up delete ($code) says why', (tester) async {
      final api = _api(settlements: [settlementJson(groupId: flatId)])
        ..on('DELETE', '/v1/settlements/st1', (_) => _refusal(code));
      await openSplits(tester, api, location: '/group/$flatId');
      await _tap(tester, find.text('Settled ₹1,240 · 12 Dec 2026'));
      await _tap(tester, find.byKey(const ValueKey('settle-detail-delete')));
      await _tap(tester, find.text('Delete').last);
      expect(find.text(message), findsOneWidget);
    });
  }

  shellTest('a refused settle-up says why and keeps the amount', (
    tester,
  ) async {
    final api = _api();
    await openSplits(tester, api, location: '/settle/$rohanId');
    await tester.enterText(find.widgetWithText(TextField, '1240'), '99');
    await _tap(tester, find.text('Record a payment I received'));
    expect(api.count('POST', '/v1/settlements'), 1);
    expect(find.text(_left), findsOneWidget);
    expect(find.widgetWithText(TextField, '99'), findsOneWidget);
  });
}
