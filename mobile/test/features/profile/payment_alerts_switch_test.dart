import 'dart:convert';

import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'package:flutter/material.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/fake_host_api.dart';
import '../../support/flow_harness.dart';
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart';
import '../../support/shell_harness.dart';

/// A host whose RECEIVE_SMS grant is changed by the prompt, and which counts
/// the SMS prompts.
class _Host extends FakeHostApi {
  int smsPrompts = 0;
  bool failNative = false;

  @override
  Future<void> setPaymentAlerts(bool enabled) async {
    if (failNative) throw StateError('native down');
    await super.setPaymentAlerts(enabled);
  }

  @override
  Future<bool> requestReceiveSms() async {
    smsPrompts++;
    receiveSms = true;
    return true;
  }
}

/// A notification permission that is refused and counts the prompts.
class _Perm extends FakeNotifications {
  _Perm({required bool granted, this.allows = true}) {
    this.granted = granted;
  }

  final bool allows;

  @override
  Future<bool> request() async {
    asked++;
    if (allows) granted = true;
    return allows;
  }
}

Finder get _alertsRow => find.widgetWithText(SwitchRow, 'Payment alerts');

Finder get _alertsSwitch =>
    find.descendant(of: _alertsRow, matching: find.byType(FincyToggle));

Future<_Rig> _open(
  WidgetTester tester, {
  required _Perm perm,
  bool smsGranted = true,
  TargetPlatform platform = TargetPlatform.android,
  String? stored,
  bool receiveSms = false,
}) async {
  final engine = await openEngine(tester);
  final host = _Host()..receiveSms = receiveSms;
  final keys = MemoryKeyStore();
  if (stored != null) await keys.write('payment_alerts', utf8.encode(stored));
  final rig = ProfileRig(FakeApi());
  await rig.pump(
    tester,
    engine,
    location: '/settings/alerts',
    keys: keys,
    host: host,
    smsGranted: smsGranted,
    overrides: [
      notificationPermissionProvider.overrideWithValue(perm),
      platformProvider.overrideWithValue(platform),
    ],
  );
  return _Rig(host, keys);
}

class _Rig {
  _Rig(this.host, this.keys);

  final _Host host;
  final MemoryKeyStore keys;
}

Future<void> _tapSwitch(WidgetTester tester) async {
  await see(tester, _alertsRow);
  await tester.tap(
    find.descendant(of: _alertsRow, matching: find.text('Payment alerts')),
  );
  await settleReal(tester);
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
  await settleReal(tester);
}

void main() {
  shellTest('the switch shows its subtitle and follows the stored flag', (
    tester,
  ) async {
    await _open(
      tester,
      perm: _Perm(granted: true),
      stored: 'on',
      receiveSms: true,
    );
    await see(tester, _alertsRow);
    expect(
      find.text('A notification for each payment, with Split and Change'),
      findsOneWidget,
    );
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
  });

  shellTest('with nothing stored and no permission the switch is off', (
    tester,
  ) async {
    await _open(tester, perm: _Perm(granted: false));
    await see(tester, _alertsRow);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isFalse);
  });

  shellTest('on with the permission granted enables and syncs', (tester) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'off');
    rig.host.receiveSms = true;
    await _tapSwitch(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    expect(rig.host.alertCalls, contains('enabled:true'));
    expect(rig.host.smsPrompts, 0);
    expect(utf8.decode((await rig.keys.read('payment_alerts'))!), 'on');
  });

  shellTest('on asks the system permission when it is not granted', (
    tester,
  ) async {
    final perm = _Perm(granted: false);
    final rig = await _open(
      tester,
      perm: perm,
      smsGranted: false,
      stored: 'off',
    );
    await _tapSwitch(tester);
    expect(perm.asked, 1);
    expect(rig.host.alertCalls, contains('enabled:true'));
  });

  shellTest('a refused permission keeps it off with a way to Settings', (
    tester,
  ) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: false, allows: false),
      stored: 'off',
    );
    await _tapSwitch(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isFalse);
    expect(rig.host.alertCalls, isNot(contains('enabled:true')));
    expect(find.text('Allow notifications in Settings'), findsOneWidget);
    await tester.tap(find.text('Open settings'));
    await tester.pump();
    expect(rig.host.settingsOpened, 1);
  });

  shellTest('Android discloses, then asks for RECEIVE_SMS on Continue', (
    tester,
  ) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'off');
    await _tapSwitch(tester);
    expect(find.text('Read new bank SMS for alerts'), findsOneWidget);
    expect(
      find.textContaining('reads new bank SMS in the background'),
      findsOneWidget,
    );
    expect(rig.host.smsPrompts, 0);
    await tester.tap(find.text('Continue'));
    await settleReal(tester);
    expect(rig.host.smsPrompts, 1);
    expect(rig.host.alertCalls, contains('enabled:true'));
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
  });

  shellTest('Not now on the disclosure still turns alerts on, no prompt', (
    tester,
  ) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'off');
    await _tapSwitch(tester);
    await tester.tap(find.text('Not now'));
    await settleReal(tester);
    expect(rig.host.smsPrompts, 0);
    expect(rig.host.alertCalls, contains('enabled:true'));
    // Alerts are on (email and app alerts still post); only bank SMS lack
    // the permission, and the subtitle says so.
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    expect(
      find.text('Alerts for bank SMS need SMS permission'),
      findsOneWidget,
    );
  });

  Future<void> declineAppOpenPrompt(WidgetTester tester) async {
    // The app-open disclosure is due once; the user declines it.
    await see(tester, find.text('Not now'));
    await tester.tap(find.text('Not now'));
    await settleReal(tester);
    await see(tester, _alertsRow);
  }

  shellTest('with RECEIVE_SMS missing the switch stays on and the subtitle '
      'offers Allow, which asks again', (tester) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'on');
    await declineAppOpenPrompt(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    expect(
      find.text('Alerts for bank SMS need SMS permission'),
      findsOneWidget,
    );
    expect(rig.host.smsPrompts, 0);
    await tester.tap(find.byKey(const ValueKey('switch-row-action')));
    await settleReal(tester);
    expect(find.text('Read new bank SMS for alerts'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await settleReal(tester);
    expect(rig.host.smsPrompts, 1);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    expect(find.text('Alerts for bank SMS need SMS permission'), findsNothing);
    expect(
      find.text('A notification for each payment, with Split and Change'),
      findsOneWidget,
    );
  });

  shellTest('Allow then Not now leaves alerts on and the subtitle', (
    tester,
  ) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'on');
    await declineAppOpenPrompt(tester);
    await tester.tap(find.byKey(const ValueKey('switch-row-action')));
    await settleReal(tester);
    await tester.tap(find.text('Not now'));
    await settleReal(tester);
    expect(rig.host.smsPrompts, 0);
    expect(utf8.decode((await rig.keys.read('payment_alerts'))!), 'on');
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    expect(
      find.text('Alerts for bank SMS need SMS permission'),
      findsOneWidget,
    );
  });

  shellTest('tapping the switch while RECEIVE_SMS is missing turns alerts '
      'off', (tester) async {
    final rig = await _open(tester, perm: _Perm(granted: true), stored: 'on');
    await declineAppOpenPrompt(tester);
    await _tapSwitch(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isFalse);
    expect(utf8.decode((await rig.keys.read('payment_alerts'))!), 'off');
    expect(rig.host.alertCalls, contains('enabled:false'));
    expect(find.text('Alerts for bank SMS need SMS permission'), findsNothing);
  });

  shellTest('the button at the bottom turns alerts on', (tester) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: true),
      stored: 'off',
      receiveSms: true,
    );
    await tester.tap(find.text('Turn on alerts'));
    await settleReal(tester);
    expect(utf8.decode((await rig.keys.read('payment_alerts'))!), 'on');
    expect(rig.host.alertCalls, contains('enabled:true'));
    expect(find.text('Turn on alerts'), findsNothing);
  });

  shellTest('the switch shows off while the permission is revoked, on again '
      'once it is allowed', (tester) async {
    final perm = _Perm(granted: true);
    await _open(tester, perm: perm, stored: 'on', receiveSms: true);
    await see(tester, _alertsRow);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
    perm.granted = false;
    await _resume(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isFalse);
    perm.granted = true;
    await _resume(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isTrue);
  });

  shellTest('no RECEIVE_SMS prompt without SMS consent', (tester) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: true),
      smsGranted: false,
      stored: 'off',
    );
    await _tapSwitch(tester);
    expect(rig.host.smsPrompts, 0);
    expect(rig.host.alertCalls, contains('enabled:true'));
  });

  shellTest('iPhone never asks for RECEIVE_SMS', (tester) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: true),
      platform: TargetPlatform.iOS,
      stored: 'off',
    );
    await _tapSwitch(tester);
    expect(rig.host.smsPrompts, 0);
    expect(rig.host.alertCalls, contains('enabled:true'));
  });

  shellTest('a native failure tells the user', (tester) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: true),
      smsGranted: false,
      stored: 'off',
    );
    rig.host.failNative = true;
    await _tapSwitch(tester);
    expect(find.text('That did not work. Try again.'), findsOneWidget);
  });

  shellTest('off disables the native side and cancels the alerts', (
    tester,
  ) async {
    final rig = await _open(
      tester,
      perm: _Perm(granted: true),
      stored: 'on',
      receiveSms: true,
    );
    await _tapSwitch(tester);
    expect(tester.widget<FincyToggle>(_alertsSwitch).value, isFalse);
    expect(rig.host.alertCalls, ['enabled:false', 'cancelAll']);
    expect(utf8.decode((await rig.keys.read('payment_alerts'))!), 'off');
  });
}
