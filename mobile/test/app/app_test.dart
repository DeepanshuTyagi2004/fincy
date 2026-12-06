import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fincy/app/app.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/onboarding/welcome_page.dart';
import 'package:fincy/platform/contract.g.dart' show SmsPermissionStateMsg;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final bundleJson = File('assets/parser/bundle.json').readAsStringSync();
  late Directory dir;
  late MemoryKeyStore keys;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('app');
    keys = MemoryKeyStore();
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> run(WidgetTester tester) async {
    final app = (await tester.runAsync(
      () => startApp(
        keys: keys,
        dataDir: () async => dir,
        bundleJson: () async => bundleJson,
        host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
      ),
    ))!;
    // The hero sculpture drifts for ever; reduced motion holds it still.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
  }

  /// Unmounts the app and closes its engine.
  Future<void> finish(WidgetTester tester) async {
    final engine = ProviderScope.containerOf(
      tester.element(find.byType(FincyApp)),
    ).read(engineProvider);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    await tester.runAsync(engine.close);
  }

  testWidgets('a first run starts on the welcome page', (tester) async {
    await run(tester);
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(find.byType(HomePage), findsNothing);
    await finish(tester);
  });

  testWidgets('an unreadable first-run flag starts on welcome, no crash', (
    tester,
  ) async {
    keys = _FlagReadFails();
    await run(tester);
    expect(find.byType(WelcomePage), findsOneWidget);
    await finish(tester);
  });

  testWidgets('startApp opens the ledger and shows Home', (tester) async {
    await markOnboarded(keys);
    await run(tester);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.textContaining('started fresh'), findsNothing);
    await finish(tester);
  });

  testWidgets('a lost key shows the fresh-start notice once', (tester) async {
    await markOnboarded(keys);
    await run(tester);
    await finish(tester);
    keys.values.remove('ledger_db_key');
    await run(tester);
    expect(
      find.text(
        'Fincy could not open your saved data on this device, so it started '
        'fresh.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.textContaining('started fresh'), findsNothing);
    await finish(tester);
  });

  group('startup failure', () {
    Future<Widget> startWith(KeyStore store) => startApp(
      keys: store,
      dataDir: () async => dir,
      bundleJson: () async => bundleJson,
      host: FakeHostApi(permission: SmsPermissionStateMsg.denied),
    );

    void setUpView(WidgetTester tester, {bool dark = true, double scale = 1}) {
      tester.view
        ..physicalSize = const Size(390, 844)
        ..devicePixelRatio = 1;
      tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light
        ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(
          disableAnimations: true,
        );
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearAllTestValues();
      });
    }

    for (final dark in [true, false]) {
      testWidgets('a key store that cannot write shows the error screen '
          '(dark: $dark, 320 dp, text 2.0)', (tester) async {
        final store = _FlakyKeys()..failWrites = true;
        final app = (await tester.runAsync(() => startWith(store)))!;
        setUpView(tester, dark: dark, scale: 2);
        tester.view.physicalSize = const Size(320, 568);
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        expect(find.text('Fincy could not start'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.textContaining('secret-detail'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Try again starts the app when the second attempt works', (
      tester,
    ) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);

      store.failWrites = false;
      await tester.tap(find.text('Try again'));
      for (
        var i = 0;
        i < 20 && find.byType(WelcomePage).evaluate().isEmpty;
        i++
      ) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.text('Fincy could not start'), findsNothing);
      await finish(tester);
    });

    testWidgets('a failing retry stays on the error screen, one at a time', (
      tester,
    ) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(store.writes, 1);

      final hold = store.hold = Completer<void>();
      await tester.tap(find.text('Try again'));
      await tester.tap(find.text('Try again'));
      hold.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await tester.pumpAndSettle();
      expect(store.writes, 2);
      expect(find.text('Fincy could not start'), findsOneWidget);
    });
  });
}

class _FlagReadFails extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) =>
      name == 'onboarding_done' ? throw StateError('down') : super.read(name);
}

class _FlakyKeys extends MemoryKeyStore {
  bool failWrites = false;
  int writes = 0;
  Completer<void>? hold;

  @override
  Future<void> write(String name, List<int> value) async {
    writes++;
    await hold?.future;
    if (failWrites) throw StateError('secret-detail');
    await super.write(name, value);
  }
}
