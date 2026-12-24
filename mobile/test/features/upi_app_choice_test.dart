import 'dart:convert';
import 'dart:typed_data';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart' show hostApiProvider;
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart' show keyStoreProvider;
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/scan_to_pay.dart'
    show initialScanToPayProvider, scanToPayAvailableProvider;
import 'package:fincy/features/scan/upi_app_choice.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/platform/upi_handoff.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/list_search_checks.dart';
import '../support/fake_host_api.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

const _uri = 'upi://pay?pa=shop@okbank&pn=Shop%20One&am=10.00';

/// A 1 x 1 PNG.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

UpiAppMsg _app(String package, String label, {Uint8List? icon}) =>
    UpiAppMsg(packageName: package, label: label, icon: icon ?? _png);

class _BrokenKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('keystore');

  @override
  Future<void> write(String name, List<int> value) async =>
      throw StateError('keystore');
}

class _Rig {
  _Rig(this.host, this.keys);
  final FakeHostApi host;
  final KeyStore keys;
  final results = <bool>[];
}

/// A button that calls [openUpiPayment] and records the answer.
Future<_Rig> _pump(
  WidgetTester tester, {
  List<UpiAppMsg>? apps,
  KeyStore? keys,
  String? saved,
}) async {
  final host = FakeHostApi()
    ..upiApps =
        apps ?? [_app('com.a', 'Alpha Pay'), _app('com.b', 'Bravo Pay')];
  final store = keys ?? MemoryKeyStore();
  if (saved != null) await store.write('scan_upi_app', utf8.encode(saved));
  final rig = _Rig(host, store);
  await pumpFincy(
    tester,
    ProviderScope(
      overrides: [
        hostApiProvider.overrideWithValue(host),
        keyStoreProvider.overrideWithValue(store),
      ],
      child: Scaffold(
        body: Consumer(
          builder: (context, ref, _) => TextButton(
            onPressed: () async =>
                rig.results.add(await openUpiPayment(context, ref, _uri)),
            child: const Text('Pay'),
          ),
        ),
      ),
    ),
  );
  return rig;
}

Future<void> _tapPay(WidgetTester tester) async {
  await tester.tap(find.text('Pay'));
  await tester.pumpAndSettle();
}

/// Settings › Scan to pay through the real router.
Future<_Rig> _pumpSection(
  WidgetTester tester, {
  List<UpiAppMsg>? apps,
  String? saved,
}) async {
  final host = FakeHostApi()..upiApps = apps ?? [_app('com.a', 'Alpha Pay')];
  final store = MemoryKeyStore();
  if (saved != null) await store.write('scan_upi_app', utf8.encode(saved));
  await pumpFlow(
    tester,
    initial: const Ready(),
    host: host,
    keys: store,
    overrides: [
      initialScanToPayProvider.overrideWithValue(true),
      scanToPayAvailableProvider.overrideWithValue(true),
    ],
  );
  GoRouter.of(
    tester.element(find.byType(Scaffold).first),
  ).go(Routes.settingsOf('scan'));
  await tester.pumpAndSettle();
  return _Rig(host, store);
}

void main() {
  group('openUpiPayment', () {
    testWidgets('eight or more apps can be searched', (tester) async {
      final rig = await _pump(
        tester,
        apps: [for (var i = 1; i <= 8; i++) _app('com.$i', 'Pay app $i')],
      );
      await _tapPay(tester);
      await expectSearches(
        tester,
        'app 3',
        kept: find.text('Pay app 3'),
        gone: find.text('Pay app 4'),
      );
      await searchList(tester, 'app 3');
      await tester.tap(find.text('Pay app 3'));
      await tester.pumpAndSettle();
      expect(rig.host.upiPackages, ['com.3']);
    });

    testWidgets('a few apps have no search', (tester) async {
      await _pump(tester);
      await _tapPay(tester);
      expect(find.byKey(const ValueKey('list-search')), findsNothing);
    });

    testWidgets('a saved default opens directly, no picker', (tester) async {
      final rig = await _pump(tester, saved: 'com.b');
      await _tapPay(tester);
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, ['com.b']);
      expect(rig.host.upiUris, [_uri]);
      expect(find.text('Pay with'), findsNothing);
    });

    testWidgets('the first time it asks, saves the pick and opens it', (
      tester,
    ) async {
      final rig = await _pump(tester);
      await _tapPay(tester);
      expect(find.text('Pay with'), findsOneWidget);
      expect(find.text('You can change this in Settings'), findsOneWidget);
      expect(find.text('Alpha Pay'), findsOneWidget);
      expect(find.text('Bravo Pay'), findsOneWidget);
      await tester.tap(find.text('Bravo Pay'));
      await tester.pumpAndSettle();
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, ['com.b']);
      expect(utf8.decode((await rig.keys.read('scan_upi_app'))!), 'com.b');
      // The next scan skips the picker.
      await _tapPay(tester);
      expect(find.text('Pay with'), findsNothing);
      expect(rig.host.upiPackages, ['com.b', 'com.b']);
    });

    testWidgets('a default that is no longer installed asks again', (
      tester,
    ) async {
      final rig = await _pump(tester, saved: 'com.gone');
      await _tapPay(tester);
      expect(rig.host.upiPackages, ['com.gone']);
      expect(find.text('Pay with'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsNothing);
      await tester.tap(find.text('Alpha Pay'));
      await tester.pumpAndSettle();
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, ['com.gone', 'com.a']);
      expect(utf8.decode((await rig.keys.read('scan_upi_app'))!), 'com.a');
    });

    testWidgets('a default whose open throws asks again', (tester) async {
      final rig = await _pump(tester, saved: 'com.a');
      rig.host.upiFails = true;
      await _tapPay(tester);
      expect(find.text('Pay with'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('with no apps to list it opens with no package', (
      tester,
    ) async {
      final rig = await _pump(tester, apps: []);
      await _tapPay(tester);
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, [null]);
      expect(find.text('Pay with'), findsNothing);
    });

    testWidgets('a failed listing falls back to the system hand-off', (
      tester,
    ) async {
      final rig = await _pump(tester);
      rig.host.upiListFails = true;
      await _tapPay(tester);
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, [null]);
    });

    testWidgets('no apps and nothing opens is false', (tester) async {
      final rig = await _pump(tester, apps: []);
      rig.host.upiResult = OpenUpiResultMsg.noUpiApp;
      await _tapPay(tester);
      expect(rig.results, [false]);
    });

    testWidgets('closing the picker is false and saves nothing', (
      tester,
    ) async {
      final rig = await _pump(tester);
      await _tapPay(tester);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(rig.results, [false]);
      expect(rig.host.upiUris, isEmpty);
      expect(await rig.keys.read('scan_upi_app'), isNull);
    });

    testWidgets('a keystore that fails still lets the payment through', (
      tester,
    ) async {
      final rig = await _pump(tester, keys: _BrokenKeys());
      await _tapPay(tester);
      await tester.tap(find.text('Alpha Pay'));
      await tester.pumpAndSettle();
      expect(rig.results, [true]);
      expect(rig.host.upiPackages, ['com.a']);
    });

    testWidgets('an icon that does not decode shows a glyph', (tester) async {
      await _pump(
        tester,
        apps: [
          _app('com.a', 'Alpha Pay', icon: Uint8List.fromList([1, 2])),
        ],
      );
      await _tapPay(tester);
      expect(
        find.byIcon(Icons.account_balance_wallet_outlined),
        findsOneWidget,
      );
    });

    testWidgets('an unmounted context shows no picker and is false', (
      tester,
    ) async {
      final host = FakeHostApi()..upiApps = [_app('com.a', 'Alpha Pay')];
      final show = ValueNotifier(true);
      late BuildContext inner;
      late WidgetRef outer;
      await pumpFincy(
        tester,
        ProviderScope(
          overrides: [
            hostApiProvider.overrideWithValue(host),
            keyStoreProvider.overrideWithValue(MemoryKeyStore()),
          ],
          child: Consumer(
            builder: (context, ref, _) {
              outer = ref;
              return ValueListenableBuilder(
                valueListenable: show,
                builder: (_, on, _) => on
                    ? Builder(
                        builder: (c) {
                          inner = c;
                          return const SizedBox();
                        },
                      )
                    : const SizedBox(),
              );
            },
          ),
        ),
      );
      final stale = inner;
      show.value = false;
      await tester.pump();
      bool? result;
      openUpiPayment(stale, outer, _uri).then((v) => result = v);
      await tester.pumpAndSettle();
      expect(result, isFalse);
      expect(host.upiUris, isEmpty);
    });
  });

  group('Settings row', () {
    shellTest('shows "Ask on first scan" while none is chosen', (tester) async {
      await _pumpSection(tester);
      expect(find.text('Default UPI app'), findsOneWidget);
      expect(find.text('Ask on first scan'), findsOneWidget);
    });

    shellTest('shows the saved app and its icon', (tester) async {
      await _pumpSection(tester, saved: 'com.a');
      expect(find.text('Alpha Pay'), findsOneWidget);
      expect(find.byType(UpiAppIcon), findsOneWidget);
      expect(find.text('Ask on first scan'), findsNothing);
    });

    shellTest('a saved app that is gone reads as not chosen', (tester) async {
      await _pumpSection(tester, saved: 'com.gone');
      expect(find.text('Ask on first scan'), findsOneWidget);
    });

    shellTest('tapping picks and saves a new app', (tester) async {
      final rig = await _pumpSection(
        tester,
        apps: [_app('com.a', 'Alpha Pay'), _app('com.b', 'Bravo Pay')],
        saved: 'com.a',
      );
      await tester.tap(find.text('Default UPI app'));
      await tester.pumpAndSettle();
      expect(find.text('Pay with'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Bravo Pay'));
      await tester.pumpAndSettle();
      expect(utf8.decode((await rig.keys.read('scan_upi_app'))!), 'com.b');
      expect(find.text('Bravo Pay'), findsOneWidget);
    });

    shellTest('closing the picker keeps the choice', (tester) async {
      final rig = await _pumpSection(tester, saved: 'com.a');
      await tester.tap(find.text('Default UPI app'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(utf8.decode((await rig.keys.read('scan_upi_app'))!), 'com.a');
    });

    shellTest('a phone with no UPI app says so', (tester) async {
      await _pumpSection(tester, apps: []);
      await tester.tap(find.text('Default UPI app'));
      await tester.pumpAndSettle();
      expect(find.text('No UPI app found'), findsOneWidget);
      expect(find.text('Pay with'), findsNothing);
    });
  });

  group('UpiHandoff', () {
    test('apps maps the host list', () async {
      final host = FakeHostApi()..upiApps = [_app('com.a', 'Alpha Pay')];
      final apps = await UpiHandoff(host).apps();
      expect(apps.single.packageName, 'com.a');
      expect(apps.single.label, 'Alpha Pay');
      expect(apps.single.icon, _png);
    });

    test('open with a package passes it; a missing one is false', () async {
      final host = FakeHostApi()..upiApps = [_app('com.a', 'Alpha Pay')];
      final handoff = UpiHandoff(host);
      expect(await handoff.open(_uri, packageName: 'com.a'), isTrue);
      expect(await handoff.open(_uri, packageName: 'com.gone'), isFalse);
      expect(host.upiPackages, ['com.a', 'com.gone']);
      expect(await handoff.open(_uri), isTrue);
      expect(host.upiPackages.last, isNull);
    });
  });
}
