import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:fincy/app/app.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/onboarding/welcome_page.dart';
import 'package:fincy/widgets/fincy_button.dart';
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

  Future<void> seedPending() => PendingStore(keys, 'u1').write(
    const PendingState(
      members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
    ),
  );

  testWidgets('a fresh install wipes leftover pending people', (tester) async {
    await seedPending();
    await run(tester);
    expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
    await finish(tester);
  });

  testWidgets('a returning user keeps their pending people', (tester) async {
    await markOnboarded(keys);
    await seedPending();
    await run(tester);
    expect((await PendingStore(keys, 'u1').read()).members, hasLength(1));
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

    for (final dark in [true, false]) {
      testWidgets('a key read failure offers Start fresh '
          '(dark: $dark, 320 dp, text 2.0)', (tester) async {
        final store = _ReadDown()..down = true;
        final app = (await tester.runAsync(() => startWith(store)))!;
        setUpView(tester, dark: dark, scale: 2);
        tester.view.physicalSize = const Size(320, 568);
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        expect(find.text("Fincy can't unlock your data"), findsOneWidget);
        expect(find.textContaining('secure storage'), findsOneWidget);
        expect(find.text('Try again'), findsOneWidget);
        expect(find.text('Start fresh'), findsOneWidget);
        expect(find.textContaining('secret-detail'), findsNothing);
        await tester.ensureVisible(find.text('Start fresh'));
        await tester.tap(find.text('Start fresh'));
        await tester.pumpAndSettle();
        expect(find.text('Start fresh?'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Start fresh then Cancel does not open anything', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.readNames.clear();
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsNothing);
      expect(find.text("Fincy can't unlock your data"), findsOneWidget);
      expect(store.writes, 0);
      expect(store.readNames, isEmpty);
    });

    testWidgets('Start fresh then confirm opens the app with new keys', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.readNames.clear();
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FincyButton, 'Start fresh').last);
      await _untilWelcome(tester);
      expect(find.byType(WelcomePage), findsOneWidget);
      // Start over writes both keys and reads none of them (the first-run flag
      // and the pending-people index are read for the fresh-install wipe).
      expect(store.values['ledger_db_key'], hasLength(32));
      expect(store.values['fingerprint_key'], hasLength(32));
      expect(store.readNames, ['onboarding_done', 'pending_people_index']);
      await finish(tester);
    });

    testWidgets('while Try again runs the buttons are off and progress shows', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures();
      await tester.pumpWidget(app);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      bool enabled(String label) =>
          tester
              .widget<FincyButton>(find.widgetWithText(FincyButton, label))
              .onPressed !=
          null;
      expect(enabled('Try again'), isTrue);
      expect(enabled('Start fresh'), isTrue);

      final hold = store.hold = Completer<void>();
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(enabled('Try again'), isFalse);
      expect(enabled('Start fresh'), isFalse);
      // A tap on a disabled Start fresh opens nothing.
      await tester.tap(find.text('Start fresh'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Start fresh?'), findsNothing);

      hold.complete();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 600)),
      );
      await tester.pump(const Duration(seconds: 1));
      // Still down: a new error screen, idle again.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(enabled('Try again'), isTrue);
    });

    testWidgets('a fast double tap on Start fresh opens one dialog', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start fresh'));
      await tester.tap(find.text('Start fresh'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      // Cancel frees the guard: the dialog opens again.
      await tester.tap(find.text('Start fresh'));
      await tester.pumpAndSettle();
      expect(find.text('Start fresh?'), findsOneWidget);
    });

    testWidgets('a generic failure has no Start fresh', (tester) async {
      final store = _FlakyKeys()..failWrites = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);
      expect(find.text('Start fresh'), findsNothing);
    });

    testWidgets('Try again switches the screen when the failure changes', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store
        ..down = false
        ..failWrites = true;
      await tester.tap(find.text('Try again'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Fincy could not start'), findsOneWidget);
      expect(find.text('Start fresh'), findsNothing);
    });

    testWidgets('Try again starts the app after a key read failure', (
      tester,
    ) async {
      final store = _ReadDown()..down = true;
      final app = (await tester.runAsync(() => startWith(store)))!;
      setUpView(tester);
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      store.down = false;
      await tester.tap(find.text('Try again'));
      await _untilWelcome(tester);
      expect(find.byType(WelcomePage), findsOneWidget);
      await finish(tester);
    });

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
      await _untilWelcome(tester);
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

Future<void> _untilWelcome(WidgetTester tester) async {
  for (var i = 0; i < 30 && find.byType(WelcomePage).evaluate().isEmpty; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Reads throw while [down]; writes can fail too.
class _ReadDown extends MemoryKeyStore {
  bool down = false;
  bool failWrites = false;
  final readNames = <String>[];
  int writes = 0;
  Completer<void>? hold;

  @override
  Future<List<int>?> read(String name) async {
    await hold?.future;
    readNames.add(name);
    if (down) throw StateError('secret-detail');
    return super.read(name);
  }

  @override
  Future<void> write(String name, List<int> value) async {
    writes++;
    if (failWrites) throw StateError('secret-detail');
    await super.write(name, value);
  }
}
