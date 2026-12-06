import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/features/splits/group_page.dart';
import 'package:fincy/features/splits/invite_page.dart';
import 'package:fincy/features/splits/invites.dart';
import 'package:fincy/features/splits/join_group_page.dart';
import 'package:fincy/features/splits/share_text.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy/features/splits/splits_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/states.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/shell_harness.dart';
import '../../support/splits_app.dart';
import '../../support/splits_harness.dart';

const _code = 'K7M2QX9P';

FakeApi _api({
  List<FakeReply>? create,
  List<FakeReply>? revoke,
  List<FakeReply>? join,
}) {
  final api = splitsApi();
  api.reply(
    'POST',
    '/v1/groups/$flatId/invites',
    create ??
        [
          const FakeReply(201, {
            'code': _code,
            'expiresAt': '2026-12-13T10:00:00.000Z',
          }),
        ],
  );
  api.reply(
    'DELETE',
    '/v1/groups/$flatId/invites/$_code',
    revoke ?? [const FakeReply(204)],
  );
  api.reply('POST', '/v1/groups/join', join ?? [FakeReply(200, groupDetail())]);
  return api;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool _enabled(WidgetTester tester, String label) =>
    tester
        .widget<FincyButton>(find.widgetWithText(FincyButton, label))
        .onPressed !=
    null;

class _Clipboard {
  String? text;
}

_Clipboard _mockClipboard(WidgetTester tester) {
  final clip = _Clipboard();
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        clip.text = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return clip;
}

void main() {
  group('invite code rules', () {
    test('the real sharer is the share sheet', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(inviteSharerProvider), same(shareTextExternally));
    });

    test('cleaning upper-cases, drops other characters, caps at 8', () {
      expect(cleanInviteCode('k7m2 qx9p'), 'K7M2QX9P');
      expect(cleanInviteCode('K7M2-QX9P-ZZZ'), 'K7M2QX9P');
      expect(cleanInviteCode('0O1I'), isEmpty);
      expect(cleanInviteCode('abc'), 'ABC');
    });

    test('every character of the alphabet is kept', () {
      expect(inviteAlphabet.length, 32);
      expect(cleanInviteCode(inviteAlphabet.substring(0, 8)), 'ABCDEFGH');
    });

    test('the formatter puts the cursor at the end', () {
      final out = const InviteCodeFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'ab1c'),
      );
      expect(out.text, 'ABC');
      expect(out.selection.baseOffset, 3);
    });

    test('server errors map to the states the screens show', () {
      InviteFailure of(Object e) => inviteFailureOf(e);
      expect(
        of(const ApiException(404, code: 'invite_invalid')),
        InviteFailure.invalid,
      );
      expect(
        of(const ApiException(409, code: 'group_full')),
        InviteFailure.full,
      );
      expect(
        of(const ApiException(429, code: 'rate_limited')),
        InviteFailure.rateLimited,
      );
      expect(of(const ApiException.network()), InviteFailure.offline);
      expect(
        of(const ApiException(404, code: 'not_found')),
        InviteFailure.failed,
      );
      expect(of(const ApiException(500)), InviteFailure.failed);
      expect(of(StateError('x')), InviteFailure.failed);
    });
  });

  group('invite from the group screen', () {
    shellTest('makes a code and shows it with its expiry', (tester) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await _tap(tester, find.text('Invite with a code'));
      expect(find.byType(GroupInvitePage), findsOneWidget);
      expect(api.count('POST', '/v1/groups/$flatId/invites'), 1);
      expect(find.text('K7M2 QX9P'), findsOneWidget);
      expect(find.text('Expires 13 Dec 2026'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Invite code K 7 M 2 Q X 9 P'),
        findsOneWidget,
      );
    });

    shellTest('Copy puts the bare code on the clipboard', (tester) async {
      final clip = _mockClipboard(tester);
      await openSplits(tester, _api(), location: '/group/$flatId/invite');
      await _tap(tester, find.text('Copy code'));
      expect(clip.text, _code);
      expect(find.text('Code copied'), findsOneWidget);
    });

    shellTest('Share hands the system sheet the code and a hint', (
      tester,
    ) async {
      final shared = <String>[];
      await openSplits(
        tester,
        _api(),
        location: '/group/$flatId/invite',
        overrides: [
          inviteSharerProvider.overrideWithValue((t) async => shared.add(t)),
        ],
      );
      await _tap(tester, find.text('Share'));
      expect(shared, hasLength(1));
      expect(shared.single, contains(_code));
      expect(shared.single, contains('Join a group'));
    });

    shellTest('no share sheet on the device: it copies instead', (
      tester,
    ) async {
      final clip = _mockClipboard(tester);
      await openSplits(
        tester,
        _api(),
        location: '/group/$flatId/invite',
        overrides: [
          inviteSharerProvider.overrideWithValue(
            (_) async => throw PlatformException(code: 'none'),
          ),
        ],
      );
      await _tap(tester, find.text('Share'));
      expect(clip.text, _code);
      expect(find.text('Code copied'), findsOneWidget);
    });

    shellTest('Revoke deletes the code and goes back to the group', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api, location: '/group/$flatId');
      await _tap(tester, find.text('Invite with a code'));
      await _tap(tester, find.text('Revoke code'));
      expect(api.count('DELETE', '/v1/groups/$flatId/invites/$_code'), 1);
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.byType(GroupInvitePage), findsNothing);
    });

    shellTest('Revoke on a direct open goes to the Splits tab', (tester) async {
      await openSplits(tester, _api(), location: '/group/$flatId/invite');
      await _tap(tester, find.text('Revoke code'));
      expect(find.byType(SplitsPage), findsOneWidget);
    });

    shellTest('a failed revoke keeps the code and says so', (tester) async {
      final api = _api(revoke: [const FakeReply(500)]);
      await openSplits(tester, api, location: '/group/$flatId/invite');
      await _tap(tester, find.text('Revoke code'));
      expect(find.text('K7M2 QX9P'), findsOneWidget);
      expect(find.text('Something went wrong. Try again.'), findsOneWidget);
      // The buttons work again.
      expect(_enabled(tester, 'Share'), isTrue);
    });

    for (final (name, reply, text) in [
      (
        'rate limited',
        const FakeReply(429, {'error': 'rate_limited'}),
        'Too many tries. Wait a minute and try again.',
      ),
      (
        'server error',
        const FakeReply(500),
        'Something went wrong. Try again.',
      ),
    ]) {
      shellTest('$name while making a code: message and a working retry', (
        tester,
      ) async {
        final api = _api(
          create: [
            reply,
            const FakeReply(201, {
              'code': _code,
              'expiresAt': '2026-12-13T10:00:00.000Z',
            }),
          ],
        );
        await openSplits(tester, api, location: '/group/$flatId/invite');
        expect(find.byType(ErrorState), findsOneWidget);
        expect(find.text(text), findsOneWidget);
        await _tap(tester, find.text('Try again'));
        expect(find.text('K7M2 QX9P'), findsOneWidget);
      });
    }

    shellTest('offline while making a code', (tester) async {
      final api = _api()
        ..on(
          'POST',
          '/v1/groups/$flatId/invites',
          (_) => throw StateError('x'),
        );
      await openSplits(tester, api, location: '/group/$flatId/invite');
      expect(
        find.text('No connection. Check your internet and try again.'),
        findsOneWidget,
      );
    });

    shellTest('the code fits at 320 px and 2.0 text scale', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/group/$flatId/invite',
        size: const Size(320, 640),
        textScale: 2,
      );
      expect(find.text('K7M2 QX9P'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    shellTest('light theme', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/group/$flatId/invite',
        dark: false,
      );
      expect(find.text('K7M2 QX9P'), findsOneWidget);
    });
  });

  group('join a group', () {
    Future<void> type(WidgetTester tester, String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.pumpAndSettle();
    }

    bool enabled(WidgetTester tester) => _enabled(tester, 'Join');

    shellTest('the Splits tab opens it; the code joins and opens the group', (
      tester,
    ) async {
      final api = _api();
      await openSplits(tester, api);
      await _tap(tester, find.text('Join a group'));
      expect(find.byType(JoinGroupPage), findsOneWidget);
      expect(enabled(tester), isFalse);
      await type(tester, 'k7m2-qx9');
      expect(find.text('K7M2QX9'), findsOneWidget);
      expect(enabled(tester), isFalse);
      await type(tester, 'k7m2 qx9p');
      expect(find.text('K7M2QX9P'), findsOneWidget);
      expect(enabled(tester), isTrue);
      await _tap(tester, find.text('Join'));
      expect(
        api.requests.singleWhere((r) => r.path == '/v1/groups/join').body,
        {'code': _code},
      );
      expect(find.byType(GroupPage), findsOneWidget);
      expect(find.text('Flat 302 · 3 people'), findsOneWidget);
    });

    for (final (name, reply, text) in [
      (
        'invite_invalid',
        const FakeReply(404, {'error': 'invite_invalid'}),
        'That code is not valid, or it has expired. Ask for a new one.',
      ),
      (
        'group_full',
        const FakeReply(409, {'error': 'group_full'}),
        'This group is full, so no one else can join.',
      ),
      (
        'rate limited',
        const FakeReply(429, {'error': 'rate_limited'}),
        'Too many tries. Wait a minute and try again.',
      ),
      (
        'other failure',
        const FakeReply(500),
        'Something went wrong. Try again.',
      ),
    ]) {
      shellTest('$name shows its message; typing clears it', (tester) async {
        final api = _api(join: [reply, FakeReply(200, groupDetail())]);
        await openSplits(tester, api, location: '/groups/join');
        await type(tester, _code);
        await _tap(tester, find.text('Join'));
        expect(find.text(text), findsOneWidget);
        expect(find.byType(JoinGroupPage), findsOneWidget);
        expect(enabled(tester), isTrue);
        await type(tester, 'K7M2QX9');
        expect(find.text(text), findsNothing);
      });
    }

    shellTest('after a failure the same code can be tried again', (
      tester,
    ) async {
      final api = _api(
        join: [const FakeReply(429), FakeReply(200, groupDetail())],
      );
      await openSplits(tester, api, location: '/groups/join');
      await type(tester, _code);
      await _tap(tester, find.text('Join'));
      await _tap(tester, find.text('Join'));
      expect(api.count('POST', '/v1/groups/join'), 2);
      expect(find.byType(GroupPage), findsOneWidget);
    });

    shellTest('offline', (tester) async {
      final api = _api()
        ..on('POST', '/v1/groups/join', (_) => throw StateError('x'));
      await openSplits(tester, api, location: '/groups/join');
      await type(tester, _code);
      await _tap(tester, find.text('Join'));
      expect(
        find.text('No connection. Check your internet and try again.'),
        findsOneWidget,
      );
    });

    shellTest('fits at 320 px and 2.0 text scale, light theme', (tester) async {
      await openSplits(
        tester,
        _api(),
        location: '/groups/join',
        size: const Size(320, 640),
        textScale: 2,
        dark: false,
      );
      expect(find.text('Enter the code'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
