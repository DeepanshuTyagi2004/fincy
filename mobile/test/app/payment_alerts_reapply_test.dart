import 'dart:convert';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/gmail/gmail_state.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/providers.dart' show keyStoreProvider;
import 'package:fincy/app/local_data.dart';
import 'package:fincy/features/alerts/alerts_providers.dart';
import 'package:fincy/features/alerts/payment_alerts.dart';
import 'package:fincy_engine/fincy_engine.dart' show HandledHow;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/alerts/alerts_harness.dart' show alertsNow, todaySms;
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

class _GmailThrows extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) =>
      name == 'gmail_email' ? throw StateError('store down') : super.read(name);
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
  MemoryKeyStore? withKeys,
}) async {
  final engine = await openEngine(tester);
  final keys = withKeys ?? MemoryKeyStore();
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
  shellTest('at open the native state follows flag and permission', (
    tester,
  ) async {
    final host = _Host()..receiveSms = true;
    await _open(tester, host, FakeNotifications());
    expect(_enabled(host), ['enabled:true']);
  });

  shellTest('Android without RECEIVE_SMS is still on', (tester) async {
    final host = _Host();
    await _open(tester, host, FakeNotifications());
    expect(_enabled(host), ['enabled:true']);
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

  shellTest('a resume turns alerts on once the permission is granted', (
    tester,
  ) async {
    final host = _Host()..receiveSms = true;
    final perm = FakeNotifications()..granted = false;
    // Nothing chosen yet: the switch follows the permission.
    await _open(tester, host, perm, stored: '');
    expect(_enabled(host).last, 'enabled:false');
    perm.granted = true;
    await _resume(tester);
    expect(_enabled(host).last, 'enabled:true');
    expect(
      ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      ).read(paymentAlertsEnabledProvider),
      isTrue,
    );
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

  group('Gmail background flag', () {
    List<String> gmail(FakeHostApi h) =>
        h.alertCalls.where((c) => c.startsWith('gmail:')).toList();

    Future<MemoryKeyStore> linkedKeys() async {
      final keys = MemoryKeyStore();
      await keys.write('gmail_email', utf8.encode('asha@example.com'));
      return keys;
    }

    shellTest('alerts on, permission granted and Gmail linked: true', (
      tester,
    ) async {
      final host = _Host();
      await _open(
        tester,
        host,
        FakeNotifications(),
        withKeys: await linkedKeys(),
      );
      expect(gmail(host).last, 'gmail:true');
    });

    shellTest('Gmail not linked: false', (tester) async {
      final host = _Host();
      await _open(tester, host, FakeNotifications());
      expect(gmail(host), ['gmail:false']);
    });

    shellTest('a wiped address counts as not linked', (tester) async {
      final keys = MemoryKeyStore();
      await keys.write('gmail_email', const []);
      final host = _Host();
      await _open(tester, host, FakeNotifications(), withKeys: keys);
      expect(gmail(host).last, 'gmail:false');
    });

    shellTest('alerts off: false even when linked', (tester) async {
      final host = _Host();
      await _open(
        tester,
        host,
        FakeNotifications(),
        stored: 'off',
        withKeys: await linkedKeys(),
      );
      expect(gmail(host).last, 'gmail:false');
    });

    shellTest('notifications not granted: false even when linked', (
      tester,
    ) async {
      final host = _Host();
      final perm = FakeNotifications();
      await _open(tester, host, perm, withKeys: await linkedKeys());
      expect(gmail(host).last, 'gmail:true');
      perm.granted = false;
      await _resume(tester);
      expect(gmail(host).last, 'gmail:false');
    });

    shellTest('an unreadable store counts as not linked', (tester) async {
      final host = _Host();
      await _open(tester, host, FakeNotifications(), withKeys: _GmailThrows());
      expect(gmail(host).last, 'gmail:false');
    });

    shellTest('linking and unlinking send the flag again', (tester) async {
      final keys = MemoryKeyStore();
      final host = _Host();
      await _open(tester, host, FakeNotifications(), withKeys: keys);
      expect(gmail(host).last, 'gmail:false');
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      final before = gmail(host).length;
      await keys.write('gmail_email', utf8.encode('asha@example.com'));
      container
          .read(gmailStateProvider.notifier)
          .set(const Linked('asha@example.com', null));
      await _real(tester);
      expect(gmail(host).length, before + 1);
      expect(gmail(host).last, 'gmail:true');
      // A state change that keeps the account does not.
      container
          .read(gmailStateProvider.notifier)
          .set(const Syncing('asha@example.com', null, 3));
      await _real(tester);
      expect(gmail(host).length, before + 1);
      await keys.write('gmail_email', const []);
      container.read(gmailStateProvider.notifier).set(const NotLinked());
      await _real(tester);
      expect(gmail(host).length, before + 2);
      expect(gmail(host).last, 'gmail:false');
    });
  });

  group('Gmail background flag by link state', () {
    shellTest('a state that leaves Loading as NeedsReconnect sends false', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await keys.write('gmail_email', utf8.encode('other@example.com'));
      final host = _Host();
      await _open(tester, host, FakeNotifications(), withKeys: keys);
      final gmail = host.alertCalls.where((c) => c.startsWith('gmail:'));
      expect(gmail.last, 'gmail:false');
    });

    test(
      'while the link state is loading the stored address decides',
      () async {
        final keys = MemoryKeyStore();
        await keys.write('payment_alerts', utf8.encode('on'));
        await keys.write('gmail_email', utf8.encode('asha@example.com'));
        final host = FakeHostApi(inbox: sampleInbox());
        final container = ProviderContainer(
          overrides: [
            hostApiProvider.overrideWithValue(host),
            keyStoreProvider.overrideWithValue(keys),
            notificationPermissionProvider.overrideWithValue(
              FakeNotifications(),
            ),
          ],
        );
        addTearDown(container.dispose);
        await container.read(paymentAlertsProvider).applyNative();
        expect(host.alertCalls, contains('gmail:true'));
      },
    );

    shellTest('NeedsReconnect is not linked, Offline still is', (tester) async {
      final keys = MemoryKeyStore();
      await keys.write('gmail_email', utf8.encode('asha@example.com'));
      final host = _Host();
      await _open(tester, host, FakeNotifications(), withKeys: keys);
      final gmail = host.alertCalls.where((c) => c.startsWith('gmail:'));
      expect(gmail.last, 'gmail:true');
      final notifier = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      ).read(gmailStateProvider.notifier);
      notifier.set(const NeedsReconnect('asha@example.com', null));
      await _real(tester);
      expect(gmail.last, 'gmail:false');
      notifier.set(const Offline('asha@example.com', null));
      await _real(tester);
      expect(gmail.last, 'gmail:true');
    });
  });

  group('RECEIVE_SMS at app open (existing installs)', () {
    shellTest('discloses once, then asks, when alerts are on and READ_SMS '
        'is granted', (tester) async {
      final host = _Host();
      await _open(tester, host, FakeNotifications());
      expect(find.text('Read new bank SMS for alerts'), findsOneWidget);
      expect(host.receiveRequests, 0);
      // The dialog has risen into place.
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Continue'));
      await _real(tester);
      expect(host.receiveRequests, 1);
      await _resume(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Read new bank SMS for alerts'), findsNothing);
    });

    shellTest('Not now is remembered: no second disclosure', (tester) async {
      final host = _Host();
      await _open(tester, host, FakeNotifications());
      // The dialog has risen into place.
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Not now'));
      await _real(tester);
      expect(host.receiveRequests, 0);
      await _resume(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Read new bank SMS for alerts'), findsNothing);
    });

    shellTest('a wiped (empty) asked flag counts as never asked', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await keys.write('receive_sms_asked', const []);
      await _open(tester, _Host(), FakeNotifications(), withKeys: keys);
      expect(find.text('Read new bank SMS for alerts'), findsOneWidget);
    });

    shellTest('not asked when alerts are off', (tester) async {
      final off = _Host();
      await _open(tester, off, FakeNotifications(), stored: 'off');
      expect(find.text('Read new bank SMS for alerts'), findsNothing);
    });

    shellTest('not asked when RECEIVE_SMS is already granted', (tester) async {
      final host = _Host()..receiveSms = true;
      await _open(tester, host, FakeNotifications());
      expect(find.text('Read new bank SMS for alerts'), findsNothing);
    });

    shellTest('never on iPhone', (tester) async {
      final host = _Host();
      await _open(
        tester,
        host,
        FakeNotifications(),
        platform: TargetPlatform.iOS,
      );
      expect(find.text('Read new bank SMS for alerts'), findsNothing);
    });
  });

  shellTest('wiping local data stops the alerts, holds the lease across the '
      'wipe and clears the flags', (tester) async {
    final host = _Host()..receiveSms = true;
    final engine = await openEngine(tester);
    final keys = MemoryKeyStore();
    await keys.write('payment_alerts', utf8.encode('on'));
    await keys.write('receive_sms_asked', utf8.encode('yes'));
    await pumpApp(tester, engine, host: host, keys: keys);
    host.alertCalls.clear();
    final wipe = FutureProvider<void>(wipeLocalData);
    await tester.runAsync(
      () => ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      ).read(wipe.future),
    );
    expect(host.alertCalls, [
      'enabled:false',
      'cancelAll',
      'gmail:false',
      'acquire:5000',
      'release',
    ]);
    expect(await keys.read('payment_alerts'), isEmpty);
    expect(await keys.read('receive_sms_asked'), isEmpty);
  });

  shellTest('a payment handled in the app updates the alerts after a pause, '
      'once for a burst', (tester) async {
    final host = _Host()..receiveSms = true;
    final engine = await openEngine(tester, messages: todaySms([5, 6]));
    final keys = MemoryKeyStore();
    await keys.write('payment_alerts', utf8.encode('on'));
    await keys.write('receive_sms_asked', utf8.encode('yes'));
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      clock: () => alertsNow,
      importOnOpen: true,
      settle: false,
      overrides: [
        notificationPermissionProvider.overrideWithValue(FakeNotifications()),
      ],
    );
    await _real(tester);
    // The open sync posted both payments.
    final plan = await tester.runAsync(
      () => engine.alertPlan(now: () => alertsNow),
    );
    expect(plan!.newIds, isEmpty);
    host.alertCalls.clear();

    final ids = plan.show.map((p) => p.entry.id).toList();
    await tester.runAsync(() => engine.markHandled(ids[0], HandledHow.yes));
    await _real(tester);
    await tester.runAsync(() => engine.markHandled(ids[1], HandledHow.yes));
    await _real(tester);
    expect(host.alertCalls.where((c) => c.startsWith('cancel')), isEmpty);
    await tester.pump(const Duration(milliseconds: 600));
    await _real(tester);
    final cancels = host.alertCalls
        .where((c) => c.startsWith('cancel:'))
        .toList();
    expect(cancels, hasLength(1));
    expect(cancels.single, contains(',')); // both ids in the one sync
  });
}
