import 'dart:convert';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

class _Host extends FakeHostApi {
  _Host({this.fail = false}) : super(inbox: sampleInbox());

  final bool fail;

  @override
  Future<void> setPaymentAlerts(bool enabled) async {
    if (fail) throw StateError('native down');
    await super.setPaymentAlerts(enabled);
  }
}

Future<void> _real(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
}

Future<void> _resume(WidgetTester tester) async {
  for (final s in [
    AppLifecycleState.inactive,
    AppLifecycleState.paused,
    AppLifecycleState.inactive,
    AppLifecycleState.resumed,
  ]) {
    tester.binding.handleAppLifecycleStateChanged(s);
  }
  await _real(tester);
}

Future<void> _open(
  WidgetTester tester,
  FakeHostApi host,
  FakeNotifications perm, {
  TargetPlatform platform = TargetPlatform.android,
  AuthState auth = const Ready(),
  String stored = 'on',
}) async {
  final engine = await openEngine(tester);
  final keys = MemoryKeyStore();
  await keys.write('payment_alerts', utf8.encode(stored));
  await pumpApp(
    tester,
    engine,
    host: host,
    keys: keys,
    platform: platform,
    importOnOpen: true,
    settle: false,
    overrides: [
      initialAuthStateProvider.overrideWithValue(auth),
      notificationPermissionProvider.overrideWithValue(perm),
    ],
  );
  await _real(tester);
}

List<String> _enabled(FakeHostApi h) =>
    h.alertCalls.where((c) => c.startsWith('enabled:')).toList();

void main() {
  shellTest(
    'at open the native state follows flag, permission and RECEIVE_SMS',
    (tester) async {
      final host = _Host()..receiveSms = true;
      await _open(tester, host, FakeNotifications());
      expect(_enabled(host), ['enabled:true']);
    },
  );

  shellTest('Android without RECEIVE_SMS stays off', (tester) async {
    final host = _Host();
    await _open(tester, host, FakeNotifications());
    expect(_enabled(host), ['enabled:false']);
  });

  shellTest('iPhone ignores RECEIVE_SMS', (tester) async {
    final host = _Host();
    await _open(
      tester,
      host,
      FakeNotifications(),
      platform: TargetPlatform.iOS,
    );
    expect(_enabled(host), ['enabled:true']);
  });

  shellTest('a switch that is off stays off', (tester) async {
    final host = _Host()..receiveSms = true;
    await _open(tester, host, FakeNotifications(), stored: 'off');
    expect(_enabled(host), ['enabled:false']);
  });

  shellTest('a resume re-applies false once the permission is revoked', (
    tester,
  ) async {
    final host = _Host()..receiveSms = true;
    final perm = FakeNotifications();
    await _open(tester, host, perm);
    expect(_enabled(host).last, 'enabled:true');
    perm.granted = false;
    await _resume(tester);
    expect(_enabled(host).last, 'enabled:false');
  });

  shellTest('nothing is applied while the user is not ready', (tester) async {
    final host = _Host()..receiveSms = true;
    await _open(tester, host, FakeNotifications(), auth: const SignedOut());
    await _resume(tester);
    expect(_enabled(host), isEmpty);
  });

  shellTest('the moment the user becomes ready applies it', (tester) async {
    final host = _Host()..receiveSms = true;
    await _open(tester, host, FakeNotifications(), auth: const SignedOut());
    expect(_enabled(host), isEmpty);
    ProviderScope.containerOf(
      tester.element(find.byType(Scaffold).first),
    ).read(authStateProvider.notifier).ready();
    await _real(tester);
    expect(_enabled(host), ['enabled:true']);
  });

  shellTest('a native failure is swallowed', (tester) async {
    final host = _Host(fail: true)..receiveSms = true;
    await _open(tester, host, FakeNotifications());
    await _resume(tester);
    expect(tester.takeException(), isNull);
  });
}
