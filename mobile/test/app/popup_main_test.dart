import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/engine_container.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/popup_launch.dart';
import 'package:fincy/app/popup_main.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
import 'package:fincy/platform/popup_bridge.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/alerts/alerts_harness.dart' show alertsNow, todaySms;
import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/shell_harness.dart';

class _ThrowingClose extends FakeHostApi {
  @override
  Future<void> closePopup() async => throw PlatformException(code: 'gone');
}

OpenedContainer _opened(ProviderContainer c) =>
    OpenedContainer(container: c, startedFresh: false);

void main() {
  group('parsePopupArgs', () {
    test('accepts the id and either action', () {
      final split = parsePopupArgs(['12', 'split'])!;
      expect((split.txnId, split.action), (12, PopupAction.split));
      expect(parsePopupArgs(['7', 'change'])!.action, PopupAction.change);
    });

    test('rejects anything else', () {
      for (final bad in <List<String>>[
        [],
        ['12'],
        ['12', 'split', 'x'],
        ['abc', 'split'],
        ['-1', 'split'],
        ['12', 'delete'],
        ['12', ''],
        ['', 'split'],
        ['1/2', 'split'],
        ['1234567890123456789', 'split'],
      ]) {
        expect(parsePopupArgs(bad), isNull, reason: '$bad');
      }
    });
  });

  group('parsePopupRoute', () {
    test('only the two popup routes', () {
      expect(parsePopupRoute('fincy://popup/split/5')!.txnId, 5);
      expect(
        parsePopupRoute('fincy://popup/change/5')!.action,
        PopupAction.change,
      );
      for (final other in [null, '', '/scan', '/txn/5', 'fincy://popup/x/5']) {
        expect(parsePopupRoute(other), isNull, reason: '$other');
      }
    });
  });

  group('runPopupEntry', () {
    Future<void> opening(
      List<String> args,
      FakeHostApi host,
      Future<OpenedContainer> Function() open,
      List<Widget> shown,
    ) => runPopupEntry(
      args: args,
      host: host,
      open: open,
      bridge: PopupBridge(const MethodChannel('test/popup')),
      show: shown.add,
    );

    test('bad arguments close without opening the ledger', () async {
      final host = FakeHostApi();
      var opened = false;
      final shown = <Widget>[];
      await opening(['x', 'split'], host, () async {
        opened = true;
        throw StateError('never');
      }, shown);
      expect(opened, isFalse);
      expect(shown, isEmpty);
      expect(host.alertCalls, ['closePopup']);
    });

    test('a ledger that cannot be opened closes', () async {
      final host = FakeHostApi();
      final shown = <Widget>[];
      await opening(['1', 'split'], host, () async {
        throw StateError('no key');
      }, shown);
      expect(shown, isEmpty);
      expect(host.alertCalls, ['closePopup']);
    });

    test('a failing close call is swallowed', () async {
      await opening(['x', 'split'], _ThrowingClose(), () async {
        throw StateError('never');
      }, []);
    });

    shellTest('shows the popup; closing and Open Fincy reach the host', (
      tester,
    ) async {
      final engine = await openEngine(tester, messages: todaySms([6]));
      final host = FakeHostApi();
      final container = ProviderContainer(
        overrides: [
          engineProvider.overrideWithValue(engine),
          keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          hostApiProvider.overrideWithValue(host),
          clockSourceProvider.overrideWithValue(() => alertsNow),
          initialAuthStateProvider.overrideWithValue(const SignedOut()),
        ],
      );
      addTearDown(container.dispose);
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('test/popup'), (
            call,
          ) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(const MethodChannel('test/popup'), null),
      );
      final shown = <Widget>[];
      await opening(
        ['1', 'split'],
        host,
        () async => _opened(container),
        shown,
      );
      expect(shown, hasLength(1));
      await tester.pumpWidget(shown.single);
      await tester.pumpAndSettle();
      expect(find.text('Sign in to split'), findsOneWidget);
      await tester.tap(find.text('Open Fincy'));
      await tester.pumpAndSettle();
      expect(calls.single.method, 'openApp');
      expect(calls.single.arguments, '/home');
      expect(host.alertCalls, ['closePopup']);
    });
  });

  group('PopupBridge', () {
    test('openApp sends the route on its channel', () async {
      const channel = MethodChannel(PopupBridge.channelName);
      final calls = <MethodCall>[];
      TestWidgetsFlutterBinding.ensureInitialized();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return null;
          });
      addTearDown(
        () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, null),
      );
      await const PopupBridge().openApp('/paywall');
      expect(calls.single.method, 'openApp');
      expect(calls.single.arguments, '/paywall');
    });
  });
}
