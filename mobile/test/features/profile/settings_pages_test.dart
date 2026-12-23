import 'package:fincy/app/auth/auth_redirect.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/fincy_config.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

class _Gmail extends GmailController {
  @override
  GmailState build() => NeedsReconnect('a@b.in', null);
}

void main() {
  test('the farewell opens signed out, and only the farewell', () {
    expect(authRedirect(const SignedOut(), Routes.accountDeleted), isNull);
    expect(authRedirect(const SignedOut(), Routes.settings), Routes.signIn);
  });

  shellTest('a lost Gmail link is told on top of Settings', (tester) async {
    final rig = ProfileRig(FakeApi());
    final engine = await openEngine(tester);
    await rig.pump(
      tester,
      engine,
      location: '/settings',
      overrides: [gmailStateProvider.overrideWith(_Gmail.new)],
    );
    expect(find.text('Gmail stopped sharing bank emails'), findsOneWidget);
    await tester.tap(find.text('Link again'));
    await settleReal(tester);
    expect(find.text('Reconnect Gmail'), findsWidgets);
  });

  for (final location in [
    '/settings/appearance',
    '/settings/alerts',
    '/settings/security',
    '/settings/about',
    '/settings/privacy',
    '/settings/import',
    '/settings/delete',
    '/help/0',
    Routes.accountDeleted,
  ]) {
    for (final dark in [true, false]) {
      shellTest('$location fits 320 dp at 200% text (dark: $dark)', (
        tester,
      ) async {
        final rig = ProfileRig(FakeApi());
        final engine = await openEngine(tester);
        await rig.pump(
          tester,
          engine,
          location: location,
          size: const Size(320, 568),
          textScale: 2,
          dark: dark,
          overrides: [
            appLockSettingsProvider.overrideWithValue(FakeAppLock()),
            appVersionProvider.overrideWithValue('1.0.0'),
          ],
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}
