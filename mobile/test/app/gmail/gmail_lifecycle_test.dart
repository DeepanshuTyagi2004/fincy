import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../support/fake_host_api.dart';
import '../../support/gmail_fakes.dart';
import '../../support/memory_key_store.dart';
import '../../support/shell_harness.dart';

MemoryKeyStore _linkedKeys() => MemoryKeyStore()
  ..values['gmail_email'] = 'asha@example.com'.codeUnits
  ..values['gmail_last_sync'] =
      '${DateTime.utc(2026, 12, 8).millisecondsSinceEpoch}'.codeUnits;

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump();
}

void main() {
  shellTest('a linked account catches up on open and on resume', (
    tester,
  ) async {
    final gmail = FakeGmail();
    final engine = await openEngine(tester);
    var now = DateTime.utc(2026, 12, 9, 6);
    await pumpApp(
      tester,
      engine,
      keys: _linkedKeys(),
      importOnOpen: true,
      settle: false,
      smsGranted: false,
      clock: () => now,
      overrides: [
        gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
        gmailHttpClientProvider.overrideWithValue(gmail.client),
      ],
    );
    await _real(tester);
    expect(gmail.catchUps, hasLength(1));

    // A resume with nothing new is one profile call, no list (#141).
    now = now.add(const Duration(minutes: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _real(tester);
    expect(gmail.catchUps, hasLength(1));

    // New mail: the resume reads again.
    gmail.historyId = 'h2';
    now = now.add(const Duration(minutes: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _real(tester);
    expect(gmail.catchUps, hasLength(2));
  });

  shellTest('one poll without a Google token shows no error and no screen', (
    tester,
  ) async {
    final auth = FakeGmailAuthorizer()..token = null;
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      keys: _linkedKeys(),
      importOnOpen: true,
      settle: false,
      smsGranted: false,
      overrides: [
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailHttpClientProvider.overrideWithValue(FakeGmail().client),
      ],
    );
    await _real(tester);
    expect(auth.tokenRequests, 1);
    final c = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    );
    expect(c.read(gmailStateProvider), isA<Linked>());
  });

  shellTest('nothing is read while signed out', (tester) async {
    final gmail = FakeGmail();
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      keys: _linkedKeys(),
      importOnOpen: true,
      settle: false,
      smsGranted: false,
      overrides: [
        initialAuthStateProvider.overrideWithValue(const SignedOut()),
        gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
        gmailHttpClientProvider.overrideWithValue(gmail.client),
      ],
    );
    await _real(tester);
    expect(gmail.requests, isEmpty);
  });

  shellTest('wiping local data revokes Gmail without a screen', (tester) async {
    final auth = FakeGmailAuthorizer();
    final gmail = FakeGmail();
    final keys = _linkedKeys();
    final engine = await openEngine(tester);
    final container = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        gmailAuthorizerProvider.overrideWithValue(auth),
        gmailHttpClientProvider.overrideWithValue(gmail.client),
      ],
    );
    addTearDown(container.dispose);
    final refProvider = Provider<Ref>((ref) => ref);
    await tester.runAsync(() => wipeLocalData(container.read(refProvider)));
    // No Google screen while the app wipes itself: the account-less token,
    // checked against the linked mailbox, is revoked instead.
    expect(auth.revokes, 0);
    expect(gmail.revoked, ['tok']);
    expect(await container.read(gmailStoreProvider).email(), isNull);
  });

  shellTest('a wipe never revokes another mailbox', (tester) async {
    final gmail = FakeGmail()..profile = 'previous@example.com';
    final engine = await openEngine(tester);
    final container = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(_linkedKeys()),
        gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
        gmailHttpClientProvider.overrideWithValue(gmail.client),
      ],
    );
    addTearDown(container.dispose);
    final refProvider = Provider<Ref>((ref) => ref);
    await tester.runAsync(() => wipeLocalData(container.read(refProvider)));
    expect(gmail.revoked, isEmpty);
    expect(await container.read(gmailStoreProvider).email(), isNull);
  });

  for (final hang in [false, true]) {
    shellTest(
      'a Gmail revoke that ${hang ? 'hangs' : 'throws'} does not block the wipe',
      (tester) async {
        final gmail = FakeGmail();
        if (hang) {
          gmail.hold = (_) => Completer<void>().future;
        } else {
          gmail.override = (_) => throw http.ClientException('offline');
        }
        final engine = await openEngine(tester);
        final container = ProviderContainer(
          overrides: [
            engineProvider.overrideWithValue(engine),
            keyStoreProvider.overrideWithValue(_linkedKeys()),
            gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
            gmailHttpClientProvider.overrideWithValue(gmail.client),
            hostApiProvider.overrideWithValue(FakeHostApi()),
            wipeStepTimeoutProvider.overrideWithValue(
              const Duration(milliseconds: 50),
            ),
          ],
        );
        addTearDown(container.dispose);
        final refProvider = Provider<Ref>((ref) => ref);
        await tester.runAsync(() => wipeLocalData(container.read(refProvider)));
        expect(gmail.requests, isNotEmpty);
        expect(await container.read(gmailStoreProvider).email(), isNull);
      },
    );
  }

  shellTest('a host that throws or hangs does not block the wipe', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    for (final host in [_ThrowingHost(), _HangingHost()]) {
      final container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
          hostApiProvider.overrideWithValue(host),
          wipeStepTimeoutProvider.overrideWithValue(
            const Duration(milliseconds: 50),
          ),
        ],
      );
      addTearDown(container.dispose);
      final refProvider = Provider<Ref>((ref) => ref);
      await tester.runAsync(() => wipeLocalData(container.read(refProvider)));
    }
  });
}

class _ThrowingHost extends FakeHostApi {
  @override
  Future<void> clearNotifications() async => throw StateError('no host');
}

class _HangingHost extends FakeHostApi {
  @override
  Future<void> clearNotifications() => Completer<void>().future;
}
