import 'package:fincy/app/app.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine, LedgerEntry;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/shell_harness.dart';

Future<List<LedgerEntry>> _ledger(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLedger().first))!;

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pump(const Duration(seconds: 1));
}

void _resume(WidgetTester tester) {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.hidden,
    AppLifecycleState.paused,
    AppLifecycleState.hidden,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
}

void main() {
  shellTest('no SMS import while signed out; the first Ready starts it', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(
      permission: SmsPermissionStateMsg.granted,
      inbox: sampleInbox(),
    );
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
      settle: false,
      overrides: [
        initialAuthStateProvider.overrideWithValue(const SignedOut()),
      ],
    );
    await _real(tester);
    _resume(tester);
    await _real(tester);
    expect(await _ledger(tester, engine), isEmpty);
    expect(host.pageCalls, 0);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(FincyApp)),
    );
    container.read(authStateProvider.notifier).ready();
    await _real(tester);
    expect(await _ledger(tester, engine), hasLength(5));
  });

  shellTest('after an account delete the next resume imports nothing', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(
      permission: SmsPermissionStateMsg.granted,
      inbox: sampleInbox(),
    );
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
      settle: false,
    );
    await _real(tester);
    expect(await _ledger(tester, engine), hasLength(5));

    // The account is deleted: the ledger is wiped and nobody is signed in.
    await tester.runAsync(engine.wipe);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(FincyApp)),
    );
    container.read(authStateProvider.notifier).signOut(wipeLocal: true);
    _resume(tester);
    await _real(tester);
    expect(await _ledger(tester, engine), isEmpty);
  });
}
