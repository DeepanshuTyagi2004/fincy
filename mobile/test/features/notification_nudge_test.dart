import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/widgets/fincy_toggle.dart';
import 'dart:convert';

import 'package:fincy/app/import_controller.dart' show platformProvider;
import 'package:fincy/app/local_data.dart';
import 'package:fincy/app/notification_ingest.dart';
import 'package:fincy/features/alerts/notification_nudge.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/widgets/fincy_button.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/profile_harness.dart';
import '../support/shell_harness.dart';

/// Access fixed by the test; counts the settings opens.
class _Access extends NotificationAccess {
  _Access(this.initial);

  final bool? initial;
  int opened = 0;

  @override
  bool? build() => initial;

  @override
  Future<void> openSettings() async => opened++;

  @override
  Future<void> sync() async {}

  void set(bool? on) => state = on;
}

/// A key store whose read fails.
class _BrokenKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) async => name == notifNudgeDismissedKey
      ? throw StateError('locked')
      : super.read(name);
}

/// A key store whose write of the dismissal fails.
class _NoWriteKeys extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) async =>
      name == notifNudgeDismissedKey
      ? throw StateError('full')
      : super.write(name, value);
}

final _now = DateTime.utc(2026, 12, 9, 6);

const _message = 'Get instant payment alerts · Turn on Notification access';
final _nudge = find.text(_message);
final _allow = find.byKey(const ValueKey('notif-nudge-action'));
final _dismiss = find.byKey(const ValueKey('notif-nudge-dismiss'));
const _needsAccess = 'Notification access is needed for instant alerts';
const _needsSms = 'Alerts for bank SMS need SMS permission';
final _rowAction = find.byKey(const ValueKey('switch-row-action'));
final _extraAction = find.byKey(const ValueKey('switch-row-extra-action'));
final _openAccess = find.byKey(const ValueKey('notif-access-open'));

class _Rig {
  _Rig(this.host, this.keys, this.access);

  final FakeHostApi host;
  final MemoryKeyStore keys;
  final _Access access;
}

Future<_Rig> _open(
  WidgetTester tester, {
  String location = '/home',
  bool? access = false,
  bool alerts = true,
  bool permission = true,
  bool receiveSms = true,
  TargetPlatform platform = TargetPlatform.android,
  DateTime? dismissedAt,
  MemoryKeyStore? keys,
  double textScale = 1,
  List<Override> extra = const [],
}) async {
  final engine = await openEngine(tester, messages: sampleMessages);
  final host = FakeHostApi()..receiveSms = receiveSms;
  keys ??= MemoryKeyStore();
  // The one-time app-open SMS disclosure is not what these tests are about.
  await keys.write('receive_sms_asked', utf8.encode('yes'));
  await keys.write('payment_alerts', utf8.encode(alerts ? 'on' : 'off'));
  if (dismissedAt != null) {
    await keys.write(
      notifNudgeDismissedKey,
      utf8.encode(dismissedAt.toIso8601String()),
    );
  }
  final fake = _Access(access);
  await ProfileRig(FakeApi()).pump(
    tester,
    engine,
    location: location,
    textScale: textScale,
    keys: keys,
    host: host,
    overrides: [
      notificationPermissionProvider.overrideWithValue(
        FakeNotifications()..granted = permission,
      ),
      platformProvider.overrideWithValue(platform),
      notificationAccessProvider.overrideWith(() => fake),
      ...extra,
    ],
  );
  return _Rig(host, keys, fake);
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
  group('Home notice', () {
    shellTest('shows when alerts are on and access is off (Android, Ready)', (
      tester,
    ) async {
      await _open(tester);
      expect(_nudge, findsOneWidget);
      expect(find.text('Allow'), findsOneWidget);
    });

    shellTest('hidden when access is on', (tester) async {
      await _open(tester, access: true);
      expect(_nudge, findsNothing);
    });

    shellTest('hidden when the stored flag is off', (tester) async {
      await _open(tester, alerts: false);
      expect(_nudge, findsNothing);
    });

    shellTest('hidden when the notification permission is missing', (
      tester,
    ) async {
      await _open(tester, permission: false);
      expect(_nudge, findsNothing);
    });

    shellTest('hidden while access is not known yet', (tester) async {
      await _open(tester, access: null);
      expect(_nudge, findsNothing);
    });

    shellTest('hidden on iPhone', (tester) async {
      await _open(tester, platform: TargetPlatform.iOS);
      expect(_nudge, findsNothing);
    });

    shellTest('Allow shows the disclosure, Not now opens nothing', (
      tester,
    ) async {
      final rig = await _open(tester);
      await tester.tap(_allow);
      await settleReal(tester);
      expect(find.text('Read payment notifications'), findsOneWidget);
      expect(find.textContaining('never leaves your phone'), findsOneWidget);
      await tester.tap(find.widgetWithText(FincyButton, 'Not now'));
      await settleReal(tester);
      expect(rig.access.opened, 0);
      expect(_nudge, findsOneWidget);
    });

    shellTest('Allow then the disclosure Allow opens the system screen', (
      tester,
    ) async {
      final rig = await _open(tester);
      await tester.tap(_allow);
      await settleReal(tester);
      await tester.tap(
        find.widgetWithText(FincyButton, 'Allow notification access'),
      );
      await settleReal(tester);
      expect(rig.access.opened, 1);
    });

    shellTest('dismiss hides it and stores the time', (tester) async {
      final rig = await _open(tester);
      await tester.tap(_dismiss);
      await settleReal(tester);
      expect(_nudge, findsNothing);
      expect(
        utf8.decode(rig.keys.values[notifNudgeDismissedKey]!),
        _now.toIso8601String(),
      );
    });

    shellTest('dismiss stores the live time, not the one the app opened at', (
      tester,
    ) async {
      // `nowProvider` is read once and kept; the clock keeps moving.
      var live = _now;
      final engine = await openEngine(tester, messages: sampleMessages);
      final keys = MemoryKeyStore();
      await keys.write('payment_alerts', utf8.encode('on'));
      await keys.write('receive_sms_asked', utf8.encode('yes'));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/home',
        importOnOpen: true,
        reducedMotion: true,
        keys: keys,
        host: FakeHostApi(),
        clock: () => live,
        size: const Size(390, 844),
        overrides: [
          notificationPermissionProvider.overrideWithValue(FakeNotifications()),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      live = _now.add(const Duration(days: 3, hours: 5));
      await tester.tap(_dismiss);
      await settleReal(tester);
      expect(
        utf8.decode(keys.values[notifNudgeDismissedKey]!),
        live.toIso8601String(),
      );
    });

    shellTest('wiping local data forgets the dismissal', (tester) async {
      final rig = await _open(tester);
      await tester.tap(_dismiss);
      await settleReal(tester);
      expect(_nudge, findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      await tester.runAsync(
        () => container.read(FutureProvider<void>(wipeLocalData).future),
      );
      await settleReal(tester);
      expect(rig.keys.values[notifNudgeDismissedKey], isEmpty);
      expect(container.read(notifNudgeDismissedProvider).value, isNull);
    });

    shellTest('a notification permission revoked meanwhile hides it on '
        'resume', (tester) async {
      final engine = await openEngine(tester, messages: sampleMessages);
      final keys = MemoryKeyStore();
      await keys.write('payment_alerts', utf8.encode('on'));
      final notifications = FakeNotifications()..granted = true;
      await pumpApp(
        tester,
        engine,
        initialLocation: '/home',
        importOnOpen: true,
        reducedMotion: true,
        keys: keys,
        host: FakeHostApi(),
        overrides: [
          notificationPermissionProvider.overrideWithValue(notifications),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      expect(_nudge, findsOneWidget);
      notifications.granted = false;
      await _resume(tester);
      expect(_nudge, findsNothing);
      notifications.granted = true;
      await _resume(tester);
      expect(_nudge, findsOneWidget);
    });

    shellTest('a failed write still hides it, with no error', (tester) async {
      await _open(tester, keys: _NoWriteKeys());
      await tester.tap(_dismiss);
      await settleReal(tester);
      expect(_nudge, findsNothing);
      expect(tester.takeException(), isNull);
    });

    shellTest('access on forgets the dismissal; off again shows it at once', (
      tester,
    ) async {
      final rig = await _open(tester);
      await tester.tap(_dismiss);
      await settleReal(tester);
      expect(_nudge, findsNothing);
      rig.access.set(true);
      await settleReal(tester);
      expect(rig.keys.values[notifNudgeDismissedKey], isEmpty);
      rig.access.set(false);
      await settleReal(tester);
      expect(_nudge, findsOneWidget);
    });

    shellTest('a dismissal left over from before access came on is dropped', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        access: true,
        dismissedAt: _now.subtract(const Duration(days: 1)),
      );
      expect(_nudge, findsNothing);
      expect(rig.keys.values[notifNudgeDismissedKey], isEmpty);
      rig.access.set(false);
      await settleReal(tester);
      expect(_nudge, findsOneWidget);
    });

    shellTest('a dismissal 6 days ago still hides it', (tester) async {
      await _open(
        tester,
        dismissedAt: _now.subtract(const Duration(days: 6, hours: 23)),
      );
      expect(_nudge, findsNothing);
    });

    shellTest('a dismissal 7 days ago brings it back', (tester) async {
      await _open(tester, dismissedAt: _now.subtract(const Duration(days: 7)));
      expect(_nudge, findsOneWidget);
    });

    shellTest('an unreadable store counts as never dismissed', (tester) async {
      await _open(tester, keys: _BrokenKeys());
      expect(_nudge, findsOneWidget);
    });

    shellTest('an empty stored time counts as never dismissed', (tester) async {
      final keys = MemoryKeyStore();
      await keys.write(notifNudgeDismissedKey, const []);
      await _open(tester, keys: keys);
      expect(_nudge, findsOneWidget);
    });

    shellTest('follows the system screen on resume', (tester) async {
      // The real provider: unknown until a check answers.
      final engine = await openEngine(tester, messages: sampleMessages);
      final host = FakeHostApi();
      final keys = MemoryKeyStore();
      await keys.write('payment_alerts', utf8.encode('on'));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/home',
        importOnOpen: true,
        reducedMotion: true,
        keys: keys,
        host: host,
        overrides: [
          notificationPermissionProvider.overrideWithValue(FakeNotifications()),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      // The open's own read already found access off.
      expect(_nudge, findsOneWidget);
      host.notificationAccess = true;
      await _resume(tester);
      expect(_nudge, findsNothing);
      host.notificationAccess = false;
      await _resume(tester);
      expect(_nudge, findsOneWidget);
      // A failing check leaves the state as it was.
      host.accessError = StateError('down');
      await _resume(tester);
      expect(_nudge, findsOneWidget);
    });

    shellTest('lays out at 200% text', (tester) async {
      await _open(tester, textScale: 2);
      expect(_nudge, findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Settings', () {
    Future<void> check(
      WidgetTester tester, {
      required bool access,
      required bool sms,
      required bool alerts,
      double textScale = 1,
    }) async {
      await _open(
        tester,
        location: '/settings/alerts',
        access: access,
        alerts: alerts,
        receiveSms: !sms,
        textScale: textScale,
      );
      await see(tester, find.widgetWithText(SwitchRow, 'Payment alerts'));
      expect(
        find.text(_needsAccess),
        alerts && !access ? findsOneWidget : findsNothing,
      );
      expect(
        find.text(_needsSms),
        alerts && sms ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    }

    shellTest('access off only', (tester) async {
      await check(tester, access: false, sms: false, alerts: true);
      expect(_rowAction, findsOneWidget);
      expect(_extraAction, findsNothing);
    });

    shellTest('SMS missing only', (tester) async {
      await check(tester, access: true, sms: true, alerts: true);
      expect(_rowAction, findsOneWidget);
      expect(_extraAction, findsNothing);
    });

    shellTest('both missing: two lines, SMS first, each with an action', (
      tester,
    ) async {
      await check(tester, access: false, sms: true, alerts: true);
      expect(_rowAction, findsOneWidget);
      expect(_extraAction, findsOneWidget);
      expect(
        tester.getTopLeft(find.text(_needsSms)).dy,
        lessThan(tester.getTopLeft(find.text(_needsAccess)).dy),
      );
    });

    shellTest('neither missing: the plain subtitle', (tester) async {
      await check(tester, access: true, sms: false, alerts: true);
      expect(_rowAction, findsNothing);
      expect(
        find.text('A notification for each payment, with Split and Change'),
        findsOneWidget,
      );
    });

    shellTest('alerts off: no need is shown', (tester) async {
      await check(tester, access: false, sms: true, alerts: false);
      expect(_rowAction, findsNothing);
    });

    shellTest('iPhone shows no access need', (tester) async {
      await _open(
        tester,
        location: '/settings/alerts',
        platform: TargetPlatform.iOS,
      );
      await see(tester, find.widgetWithText(SwitchRow, 'Payment alerts'));
      expect(find.text(_needsAccess), findsNothing);
      expect(_openAccess, findsNothing);
    });

    shellTest('both needs lay out at 200% text', (tester) async {
      await check(tester, access: false, sms: true, alerts: true, textScale: 2);
    });

    shellTest('Allow on the access line goes through the disclosure', (
      tester,
    ) async {
      final rig = await _open(tester, location: '/settings/alerts');
      await see(tester, find.text(_needsAccess));
      await tester.tap(_rowAction);
      await settleReal(tester);
      expect(rig.access.opened, 0);
      await tester.tap(
        find.widgetWithText(FincyButton, 'Allow notification access'),
      );
      await settleReal(tester);
      expect(rig.access.opened, 1);
    });

    shellTest('the Allow buttons are their own nodes, not in the switch', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _open(tester, location: '/settings/alerts', receiveSms: false);
      await see(tester, _extraAction);
      final switchNode = tester.getSemantics(find.byType(FincyToggle).first);
      expect(switchNode.label, contains('Payment alerts'));
      expect(switchNode.label, isNot(contains('Allow')));
      for (final action in [_rowAction, _extraAction]) {
        final node = tester.getSemantics(action);
        expect(node.label, 'Allow');
        expect(node.id, isNot(switchNode.id));
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      }
      handle.dispose();
    });

    shellTest('Allow on the second line opens the disclosure too', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        location: '/settings/alerts',
        receiveSms: false,
      );
      await see(tester, _extraAction);
      await tester.tap(_extraAction);
      await settleReal(tester);
      await tester.tap(
        find.widgetWithText(FincyButton, 'Allow notification access'),
      );
      await settleReal(tester);
      expect(rig.access.opened, 1);
    });

    shellTest('Allow on the SMS line still asks for SMS', (tester) async {
      final rig = await _open(
        tester,
        location: '/settings/alerts',
        access: true,
        receiveSms: false,
      );
      await see(tester, _rowAction);
      await tester.tap(_rowAction);
      await settleReal(tester);
      expect(find.text('Read new bank SMS for alerts'), findsOneWidget);
      expect(rig.access.opened, 0);
    });

    shellTest('the row button, access off: disclosure first', (tester) async {
      final rig = await _open(tester, location: '/settings/alerts');
      await see(tester, _openAccess);
      expect(find.text('Open Notification access'), findsOneWidget);
      expect(
        find.descendant(
          of: find.widgetWithText(ListRow, 'Read payment notifications'),
          matching: find.text('Off'),
        ),
        findsOneWidget,
      );
      await tester.tap(_openAccess);
      await settleReal(tester);
      expect(rig.access.opened, 0);
      await tester.tap(find.widgetWithText(FincyButton, 'Not now'));
      await settleReal(tester);
      expect(rig.access.opened, 0);
      await tester.tap(_openAccess);
      await settleReal(tester);
      await tester.tap(
        find.widgetWithText(FincyButton, 'Allow notification access'),
      );
      await settleReal(tester);
      expect(rig.access.opened, 1);
    });

    shellTest('the row button, access on: opens the system screen at once', (
      tester,
    ) async {
      final rig = await _open(
        tester,
        location: '/settings/alerts',
        access: true,
      );
      await see(tester, _openAccess);
      expect(
        find.descendant(
          of: find.widgetWithText(ListRow, 'Read payment notifications'),
          matching: find.text('On'),
        ),
        findsOneWidget,
      );
      await tester.tap(_openAccess);
      await settleReal(tester);
      expect(rig.access.opened, 1);
      expect(find.byType(Dialog), findsNothing);
    });

    shellTest('the row still opens the explaining page', (tester) async {
      await _open(tester, location: '/settings/alerts');
      final row = find.widgetWithText(ListRow, 'Read payment notifications');
      await see(tester, row);
      await tester.tap(row);
      await settleReal(tester);
      await see(tester, find.text('Notification access is off'));
    });

    shellTest('the access need follows the system screen on resume', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      final host = FakeHostApi();
      final keys = MemoryKeyStore();
      await keys.write('payment_alerts', utf8.encode('on'));
      await pumpApp(
        tester,
        engine,
        initialLocation: '/settings/alerts',
        importOnOpen: true,
        reducedMotion: true,
        keys: keys,
        host: host,
        overrides: [
          notificationPermissionProvider.overrideWithValue(FakeNotifications()),
          platformProvider.overrideWithValue(TargetPlatform.android),
        ],
      );
      await see(tester, find.widgetWithText(SwitchRow, 'Payment alerts'));
      expect(find.text(_needsAccess), findsOneWidget);
      host.notificationAccess = true;
      await _resume(tester);
      expect(find.text(_needsAccess), findsNothing);
    });
  });
}
