import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/engine_container.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/popup_launch.dart';
import 'package:fincy/app/popup_main.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/alerts/payment_popup.dart';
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

    test('takes the amount and payee of the header when there are four', () {
      final l = parsePopupArgs(['7', 'split', '120000', 'Diya Gupta'])!;
      expect((l.txnId, l.action), (7, PopupAction.split));
      expect((l.paise, l.payee), (120000, 'Diya Gupta'));
      // The payee is any text, even what looks like a route.
      expect(parsePopupArgs(['7', 'change', '5', 'a/b: 1'])!.payee, 'a/b: 1');
    });

    test('an old two-argument intent opens with no header text', () {
      final l = parsePopupArgs(['7', 'split'])!;
      expect((l.paise, l.payee), (null, null));
    });

    test('a bad amount or a blank payee is the two-argument form', () {
      for (final tail in <List<String>>[
        ['x', 'Diya'],
        ['0', 'Diya'],
        ['-5', 'Diya'],
        ['', 'Diya'],
        ['120000', ''],
        ['120000', '  '],
      ]) {
        final l = parsePopupArgs(['7', 'split', ...tail])!;
        expect((l.txnId, l.paise, l.payee), (7, null, null), reason: '$tail');
      }
    });

    test('rejects anything else', () {
      for (final bad in <List<String>>[
        [],
        ['12'],
        ['12', 'split', 'x'],
        ['12', 'split', '5'],
        ['12', 'split', '5', 'a', 'b'],
        ['12', 'delete', '5', 'Diya'],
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
    ) => runPopupEntry(args: args, host: host, open: open, show: shown.add);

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
      // Only the shell was drawn, then the popup closed.
      expect(shown.single, isA<PopupShellApp>());
      expect(host.alertCalls, ['closePopup']);
    });

    test('the shell closes the activity once, however often asked', () async {
      final host = FakeHostApi();
      final gate = Completer<OpenedContainer>();
      final shown = <Widget>[];
      final run = opening(['1', 'split'], host, () => gate.future, shown);
      await Future<void>.delayed(Duration.zero);
      final shell = shown.single as PopupShellApp;
      shell.onClose();
      shell.onClose();
      gate.completeError(StateError('no key'));
      await run;
      expect(host.alertCalls, ['closePopup']);
    });

    test('the shell is shown before the ledger has opened', () async {
      final host = FakeHostApi();
      final gate = Completer<OpenedContainer>();
      final shown = <Widget>[];
      final run = opening(
        ['1', 'split', '120000', 'Diya'],
        host,
        () => gate.future,
        shown,
      );
      await Future<void>.delayed(Duration.zero);
      expect(shown, hasLength(1));
      final shell = shown.single as PopupShellApp;
      expect((shell.launch.paise, shell.launch.payee), (120000, 'Diya'));
      expect(host.alertCalls, isEmpty);
      gate.completeError(StateError('no key'));
      await run;
      expect(host.alertCalls, ['closePopup']);
    });

    shellTest('the shell draws the header, no loader, and closes on a tap', (
      tester,
    ) async {
      final host = FakeHostApi();
      final shown = <Widget>[];
      final gate = Completer<OpenedContainer>();
      unawaited(
        opening(
          ['1', 'split', '120000', 'Diya'],
          host,
          () => gate.future,
          shown,
        ),
      );
      await tester.pumpWidget(shown.single);
      await tester.pump();
      expect(find.text('Split ₹1,200 · Diya'), findsOneWidget);
      expect(find.textContaining('Loading'), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      expect(host.alertCalls, ['closePopup']);
    });

    shellTest('an old two-argument intent shows the shell without a title', (
      tester,
    ) async {
      final shown = <Widget>[];
      unawaited(
        opening(
          ['1', 'split'],
          FakeHostApi(),
          () => Completer<OpenedContainer>().future,
          shown,
        ),
      );
      await tester.pumpWidget(shown.single);
      await tester.pump();
      expect(find.textContaining('Split ₹'), findsNothing);
      expect(find.byKey(const Key('split-chip-placeholder')), findsNWidgets(3));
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
          ambientMotionProvider.overrideWithValue(false),
          initialAuthStateProvider.overrideWithValue(const SignedOut()),
        ],
      );
      addTearDown(container.dispose);
      final shown = <Widget>[];
      await opening(
        ['1', 'split'],
        host,
        () async => _opened(container),
        shown,
      );
      expect(shown, hasLength(2));
      expect(shown.first, isA<PopupShellApp>());
      await tester.pumpWidget(shown.last);
      await tester.pumpAndSettle();
      expect(find.text('Sign in to split'), findsOneWidget);
      await tester.tap(find.text('Open Fincy'));
      await tester.pumpAndSettle();
      expect(host.openedAt, ['/home']);
      expect(host.alertCalls, ['closePopup']);
    });
  });
}
