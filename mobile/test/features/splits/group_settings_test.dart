import 'package:fincy/features/splits/group_avatar.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _group = '/v1/groups/$flatId';
const _invite = 'inv-1';
const _noContent = FakeReply(204, null);

Map<String, Object?> _detail({
  List<Object?>? expenses,
  String? next,
  bool invites = false,
}) => groupDetail(expenses: expenses)
  ..['nextBefore'] = next
  ..['pendingInvites'] = [
    if (invites)
      {
        'inviteId': _invite,
        'userId': '00000000-0000-4000-8000-0000000000c3',
        'name': 'Kabir Shah',
        'orbHue': 'azure',
      },
  ];

FakeApi _api({Map<String, Object?>? detail}) =>
    splitsApi(detail: detail ?? _detail());

Future<void> _openSettings(WidgetTester tester, FakeApi api) async {
  await openSplits(tester, api, location: '/group/$flatId');
  await tester.tap(find.byTooltip('Group settings'));
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Confirms the open dialog with its [label] button.
Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(Dialog), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('group settings', () {
    shellTest('rename saves', (tester) async {
      final api = _api()..on('PATCH', _group, (_) => FakeReply(200, _detail()));
      await _openSettings(tester, api);
      await tester.enterText(find.byType(TextField), 'Flat 303');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'name': 'Flat 303'});
    });

    shellTest('remove member confirm then removed', (tester) async {
      final member = '$_group/members/$rohanId';
      final api = _api()..on('DELETE', member, (_) => _noContent);
      await _openSettings(tester, api);
      await _tap(tester, find.byTooltip('Remove Rohan Mehta'));
      expect(find.text('Remove Rohan Mehta?'), findsOneWidget);
      expect(api.count('DELETE', member), 0);
      await _confirm(tester, 'Remove');
      expect(api.count('DELETE', member), 1);
    });

    shellTest('remove member with balance shows settle-up message', (
      tester,
    ) async {
      final api = _api()
        ..on(
          'DELETE',
          '$_group/members/$rohanId',
          (_) => const FakeReply(409, {'error': 'balance_not_settled'}),
        );
      await _openSettings(tester, api);
      await _tap(tester, find.byTooltip('Remove Rohan Mehta'));
      await _confirm(tester, 'Remove');
      expect(
        find.text(
          'Rohan Mehta has an unsettled balance in this group. Settle up first.',
        ),
        findsOneWidget,
      );
    });

    shellTest('pending invite can be cancelled', (tester) async {
      final api = _api(detail: _detail(invites: true))
        ..on('DELETE', '/v1/invites/$_invite', (_) => _noContent);
      await _openSettings(tester, api);
      expect(find.text('Kabir Shah'), findsOneWidget);
      await _tap(tester, find.widgetWithText(TextButton, 'Cancel'));
      expect(api.count('DELETE', '/v1/invites/$_invite'), 1);
    });

    shellTest('delete group 409 shows message', (tester) async {
      final api = _api()
        ..on(
          'DELETE',
          _group,
          (_) => const FakeReply(409, {'error': 'balance_not_settled'}),
        );
      await _openSettings(tester, api);
      await _tap(tester, find.text('Delete group'));
      await _confirm(tester, 'Delete');
      expect(
        find.text(
          'Everyone must be settled up before the group can be deleted.',
        ),
        findsOneWidget,
      );
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('leave pops to splits', (tester) async {
      final member = '$_group/members/$meId';
      final api = _api()..on('DELETE', member, (_) => _noContent);
      await _openSettings(tester, api);
      await _tap(tester, find.text('Leave group'));
      await _confirm(tester, 'Leave');
      expect(api.count('DELETE', member), 1);
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(find.byType(GroupPage), findsNothing);
    });

    shellTest('group list pages on scroll', (tester) async {
      final first = [
        for (var i = 0; i < 10; i++) expense(id: 'a$i', note: 'First $i'),
      ];
      final api =
          _api(
            detail: _detail(expenses: first, next: 'cursor-1'),
          )..on(
            'GET',
            '/v1/splits',
            (_) => FakeReply(200, {
              'items': [expense(id: 'b1', note: 'Second page')],
              'nextBefore': null,
            }),
          );
      await openSplits(tester, api, location: '/group/$flatId');
      expect(api.count('GET', '/v1/splits'), 0);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(api.count('GET', '/v1/splits'), 1);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Second page'), findsOneWidget);
      expect(api.count('GET', '/v1/splits'), 1);
    });

    shellTest('deleted expenses are hidden', (tester) async {
      final gone = expense(id: 'e2', note: 'Gone')..['deleted'] = true;
      await openSplits(
        tester,
        _api(detail: _detail(expenses: [expense(), gone])),
        location: '/group/$flatId',
      );
      expect(find.text('BESCOM electricity'), findsOneWidget);
      expect(find.text('Gone'), findsNothing);
    });

    shellTest('group without photo shows orb', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: GroupAvatar(groupId: flatId, size: 40)),
        ),
      );
      expect(find.byType(Orb), findsOneWidget);
      expect(find.byKey(const ValueKey('group-photo')), findsNothing);
    });
  });
}
