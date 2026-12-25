import 'dart:async';
import 'dart:typed_data';

import 'package:fincy/features/splits/group_avatar.dart';
import 'package:fincy/app/theme/fincy_theme.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/group_settings_sheet.dart';
import 'package:fincy/l10n/gen/app_localizations.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/silk.dart';
import 'package:fincy/widgets/states.dart';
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
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'name': 'Flat 303'});
    });

    shellTest('a changed name also saves when the field loses focus', (
      tester,
    ) async {
      final api = _api()..on('PATCH', _group, (_) => FakeReply(200, _detail()));
      await _openSettings(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(api.count('PATCH', _group), 1);
      expect(api.requests.singleWhere((r) => r.method == 'PATCH').body, {
        'name': 'Flat 303',
      });
      // Closing the sheet afterwards does not send it again.
      await _tap(tester, find.byKey(const ValueKey('group-settings-save')));
      expect(find.byType(GroupSettingsSheet), findsNothing);
      expect(api.count('PATCH', _group), 1);
    });

    shellTest('a changed name saves when the sheet is closed', (tester) async {
      final api = _api()..on('PATCH', _group, (_) => FakeReply(200, _detail()));
      await _openSettings(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      await _tap(tester, find.byKey(const ValueKey('group-settings-save')));
      expect(find.byType(GroupSettingsSheet), findsNothing);
      expect(api.count('PATCH', _group), 1);
    });

    shellTest('a rename that fails on focus loss says so', (tester) async {
      final api = _api()
        ..on('PATCH', _group, (_) => const FakeReply(500, {'error': 'x'}));
      await _openSettings(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('Check your connection and try again.'), findsOneWidget);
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

    shellTest('cancelling an invite already answered reads the group again', (
      tester,
    ) async {
      var invited = true;
      final api = _api()
        ..on('GET', _group, (_) => FakeReply(200, _detail(invites: invited)))
        ..on('DELETE', '/v1/invites/$_invite', (_) {
          invited = false;
          return const FakeReply(404, {'error': 'not_found'});
        });
      await _openSettings(tester, api);
      await _tap(tester, find.widgetWithText(TextButton, 'Cancel invite'));
      expect(find.text('Kabir Shah'), findsNothing);
      expect(find.textContaining('try again'), findsNothing);
    });

    shellTest('a long name stops at what the server takes', (tester) async {
      await _openSettings(tester, _api());
      final name = find.widgetWithText(TextField, 'Group name');
      expect(tester.widget<TextField>(name).maxLength, 60);
    });

    shellTest('pending invite can be cancelled', (tester) async {
      final api = _api(detail: _detail(invites: true))
        ..on('DELETE', '/v1/invites/$_invite', (_) => _noContent);
      await _openSettings(tester, api);
      expect(find.text('Kabir Shah'), findsOneWidget);
      await _tap(tester, find.widgetWithText(TextButton, 'Cancel invite'));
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
      // Still under the settings page.
      expect(find.byType(GroupPage, skipOffstage: false), findsOneWidget);
    });

    shellTest('settings read again after an edit can fail and retry', (
      tester,
    ) async {
      final api = _api()
        ..on('PATCH', _group, (_) => FakeReply(200, _detail()))
        ..reply('GET', _group, [
          FakeReply(200, _detail()),
          const FakeReply(500, {'error': 'boom'}),
          FakeReply(200, _detail()),
        ]);
      await _openSettings(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(find.byType(UnreachableState), findsWidgets);
      await tester.tap(find.text('Try again').last);
      await tester.pumpAndSettle();
      expect(find.text('Delete group'), findsOneWidget);
    });

    shellTest('a failed rename says so, an empty name is put back', (
      tester,
    ) async {
      final api = _api()
        ..on('PATCH', _group, (_) => const FakeReply(500, {'error': 'boom'}));
      await _openSettings(tester, api);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        '   ',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(api.count('PATCH', _group), 0);
      expect(find.widgetWithText(TextField, 'Flat 302'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Group name'),
        'Flat 303',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(api.count('PATCH', _group), 1);
      expect(find.text('Check your connection and try again.'), findsOneWidget);
    });

    shellTest('remove photo clears the group picture', (tester) async {
      final api = _api(detail: _detail()..['photoFileId'] = 'f1')
        ..on('PATCH', _group, (_) => FakeReply(200, _detail()));
      await _openSettings(tester, api);
      expect(find.text('Change photo'), findsOneWidget);
      expect(find.text('Add photo'), findsNothing);
      await _tap(tester, find.text('Remove photo'));
      final patch = api.requests.singleWhere((r) => r.method == 'PATCH');
      expect(patch.body, {'photoFileId': null});
    });

    shellTest('delete group closes the sheet and goes to splits', (
      tester,
    ) async {
      final api = _api()..on('DELETE', _group, (_) => _noContent);
      await _openSettings(tester, api);
      await _tap(tester, find.text('Delete group'));
      await _confirm(tester, 'Delete');
      expect(api.count('DELETE', _group), 1);
      expect(find.byType(SplitsPage), findsOneWidget);
      expect(find.byType(GroupPage), findsNothing);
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

    shellTest('a photo that will not decode falls back to the silk', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            fileBytesProvider(
              'f1',
            ).overrideWith((ref) async => Uint8List.fromList([1, 2, 3])),
          ],
          child: MaterialApp(
            theme: FincyTheme.dark(),
            home: const GroupAvatar(
              groupId: flatId,
              photoFileId: 'f1',
              size: 40,
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const ValueKey('group-photo')), findsOneWidget);
      expect(find.byType(Silk), findsOneWidget);
    });

    shellTest('settings show loading until the group is read', (tester) async {
      final api = splitsApi();
      final gate = Completer<void>();
      api.gate = gate.future;
      await tester.pumpWidget(
        ProviderScope(
          overrides: apiOverrides(api),
          child: MaterialApp(
            theme: FincyTheme.dark(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: GroupSettingsSheet(groupId: flatId)),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(LoadingState), findsOneWidget);
      gate.complete();
      // The silk moves for ever here: pump, do not settle.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(LoadingState), findsNothing);
      expect(find.text('Delete group'), findsOneWidget);
    });

    shellTest('group without photo shows its silk', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: FincyTheme.dark(),
            home: const GroupAvatar(groupId: flatId, size: 40),
          ),
        ),
      );
      expect(find.byType(Silk), findsOneWidget);
      expect(find.byKey(const ValueKey('group-photo')), findsNothing);
    });
  });
}
