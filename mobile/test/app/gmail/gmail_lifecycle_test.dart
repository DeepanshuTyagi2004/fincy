import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/gmail/gmail_providers.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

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
    await pumpApp(
      tester,
      engine,
      keys: _linkedKeys(),
      importOnOpen: true,
      settle: false,
      smsGranted: false,
      overrides: [
        gmailAuthorizerProvider.overrideWithValue(FakeGmailAuthorizer()),
        gmailHttpClientProvider.overrideWithValue(gmail.client),
      ],
    );
    await _real(tester);
    expect(gmail.lists, hasLength(1));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await _real(tester);
    expect(gmail.lists, hasLength(2));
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

  shellTest('wiping local data unlinks Gmail', (tester) async {
    final auth = FakeGmailAuthorizer();
    final keys = _linkedKeys();
    final engine = await openEngine(tester);
    final container = ProviderContainer(
      overrides: [
        engineProvider.overrideWithValue(engine),
        keyStoreProvider.overrideWithValue(keys),
        gmailAuthorizerProvider.overrideWithValue(auth),
      ],
    );
    addTearDown(container.dispose);
    final refProvider = Provider<Ref>((ref) => ref);
    await tester.runAsync(() => wipeLocalData(container.read(refProvider)));
    expect(auth.revokes, 1);
    // No Google screen while the app wipes itself.
    expect(auth.revokeInteractive, isFalse);
    expect(await container.read(gmailStoreProvider).email(), isNull);
  });
}
