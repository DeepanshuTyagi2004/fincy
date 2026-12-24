import 'dart:async';

import 'package:fincy/app/theme/first_run_tokens.dart';
import 'package:fincy/app/app.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/onboarding_flag.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/onboarding/import_page.dart';
import 'package:fincy/app/auth/auth_state.dart' show OnboardingStep;
import 'package:fincy/features/onboarding/sms_disclosure_page.dart';
import 'package:fincy/features/onboarding/welcome_page.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/widgets/fincy_wave.dart';
import 'package:fincy/widgets/month_wave.dart';
import 'package:fincy_engine/fincy_engine.dart'
    show FincyEngine, ImportProgress, LedgerEntry;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_host_api.dart';
import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart' show smallPhone;
import '../support/shell_harness.dart';

final _allow = find.widgetWithText(InkWell, 'Allow SMS access');
final _notNow = find.widgetWithText(InkWell, 'Not now');
final _continue = find.widgetWithText(InkWell, 'Continue');

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(FincyApp)));

/// The ledger rows; the engine needs real async, not the test's fake clock.
Future<List<LedgerEntry>> _ledger(
  WidgetTester tester,
  FincyEngine engine,
) async => (await tester.runAsync(() => engine.watchLedger().first))!;

/// A host that has not been asked yet: permission denied, prompt grants.
FakeHostApi _fresh() =>
    FakeHostApi(permission: SmsPermissionStateMsg.denied, inbox: sampleInbox());

void main() {
  // A const constructor counts as covered only when it runs at runtime; the
  // router's builders do that on some runs and not others.
  test('the SMS disclosure page keeps its step', () {
    for (final step in [null, ...OnboardingStep.values]) {
      expect(SmsDisclosurePage(step: step).step, step);
    }
  });

  shellTest('disclosure is shown before any permission request', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = _fresh();
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding',
    );
    expect(find.byType(WelcomePage), findsOneWidget);
    // The example chart ends on the total written above it.
    final wave = tester.widget<MonthWave>(find.byType(MonthWave));
    // It is a picture: a day picks nothing.
    wave.onPicked(1);
    expect(FirstRunTokens.exampleMonthPaise.last, 2475900);
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(SmsDisclosurePage), findsOneWidget);
    expect(find.text('Read bank messages on this phone'), findsOneWidget);
    expect(
      find.text(
        'Fincy reads bank and payment SMS on this phone to track your '
        'spending.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('never leaves your phone'), findsOneWidget);
    expect(find.textContaining('one-time passwords'), findsOneWidget);
    expect(find.textContaining('UPI ID is shared only if'), findsOneWidget);
    expect(
      find.textContaining(
        'While payment alerts are on, Fincy reads new bank SMS in the '
        'background to notify you, and the messages never leave your phone.',
      ),
      findsOneWidget,
    );
    expect(host.requests, 0);

    await tester.tap(_notNow);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(host.requests, 0);
    expect(await readOnboarded(keys), isTrue);
  });

  shellTest('Home Allow SMS access goes to the disclosure, not the prompt', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = _fresh();
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
      size: const Size(390, 2400),
    );
    expect(find.text('Let Fincy read bank messages'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('empty-allow-sms')));
    await tester.pumpAndSettle();
    expect(find.byType(SmsDisclosurePage), findsOneWidget);
    expect(host.requests, 0);
  });

  shellTest('granted permission imports history with progress', (tester) async {
    final engine = await openEngine(tester);
    final host = _fresh();
    final release = Completer<void>();
    host.hold = release.future;
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      smsGranted: null,
      initialLocation: '/onboarding/sms',
    );
    await tester.tap(_allow);
    // The spinner never settles while the import runs.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(host.requests, 1);
    expect(find.byType(ImportPage), findsOneWidget);
    expect(find.byType(FincyWave), findsOneWidget);
    expect(find.text('Reading your messages'), findsOneWidget);
    // The count tiles show at 0 from the first frame: no jump later.
    expect(find.bySemanticsLabel('0 payments found'), findsOneWidget);
    expect(find.text("You're all set"), findsNothing);
    // Importing is not finishing the first run: only its steps do that.
    expect(await readOnboarded(keys), isFalse);

    release.complete();
    await tester.pumpAndSettle();
    expect(find.text('Reading finished'), findsOneWidget);
    expect(find.bySemanticsLabel('5 payments found'), findsOneWidget);
    expect(find.text("You're all set"), findsOneWidget);
    expect(find.textContaining('Spent in '), findsOneWidget);
    expect(find.byType(MonthWave), findsOneWidget);
    expect(find.text('Found on your phone'), findsOneWidget);
    expect(find.text('HDFC Bank'), findsOneWidget);
    expect(find.text('Slice'), findsNothing);
    expect(find.textContaining('You can leave this screen'), findsNothing);
    expect(await _ledger(tester, engine), hasLength(5));
    expect((await tester.runAsync(engine.importState))!.backfillDone, isTrue);
  });

  shellTest('a rescan shows its own title and reason', (tester) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      host: _fresh(),
      smsGranted: null,
      initialLocation: '/onboarding/sms',
      overrides: [importControllerProvider.overrideWith(_Rescanning.new)],
    );
    await tester.tap(_allow);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ImportPage), findsOneWidget);
    expect(find.text('Reading your past SMS again'), findsOneWidget);
    expect(find.text('Fincy learned new bank formats.'), findsOneWidget);
  });

  shellTest('Continue to Home leaves the import running', (tester) async {
    final engine = await openEngine(tester);
    final host = _fresh();
    final release = Completer<void>();
    host.hold = release.future;
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      reducedMotion: true,
      initialLocation: '/onboarding/sms',
    );
    await tester.tap(_allow);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(InkWell, 'Continue to Home'));
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(
      _container(tester).read(importControllerProvider),
      isA<ImportRunning>(),
    );

    release.complete();
    await tester.pumpAndSettle();
    expect(
      _container(tester).read(importControllerProvider),
      isA<ImportDone>(),
    );
    expect(find.text('Allow SMS access'), findsNothing);
    expect(await _ledger(tester, engine), hasLength(5));
  });

  shellTest('resume catches up new messages', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: sampleInbox());
    var now = DateTime.utc(2026, 12, 9, 6);
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
      clock: () => now,
    );
    expect(
      _container(tester).read(importControllerProvider),
      isA<ImportDone>(),
    );
    expect(find.byType(HomePage), findsOneWidget);
    host.inbox.add(inboxRow(60, 'hdfc_card_spent', DateTime.utc(2026, 12, 10)));
    host.calls.clear();
    // Past the catch-up gap (#115).
    now = now.add(const Duration(minutes: 16));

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
    await tester.pumpAndSettle();
    expect(host.calls.where((c) => c == 'page-before'), isEmpty);
    expect(host.calls, contains('page-after'));
    expect(await _ledger(tester, engine), hasLength(6));
  });

  shellTest('revoked permission stops import and keeps data', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: sampleInbox());
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
    );
    expect(await _ledger(tester, engine), hasLength(5));
    expect(find.text('SMS access is off'), findsNothing);

    // Revoked in system settings while the app was in the background.
    host.permission = SmsPermissionStateMsg.denied;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      _container(tester).read(importControllerProvider),
      isA<ImportPermissionMissing>(),
    );
    expect(await _ledger(tester, engine), hasLength(5));
    expect(find.text('SMS access is off'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('permission-banner-action')));
    await tester.pumpAndSettle();
    expect(find.byType(SmsDisclosurePage), findsOneWidget);
    expect(host.requests, 0);
  });

  shellTest('revoked mid-run: the ledger keeps what was saved', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(inbox: sampleInbox())
      ..failFromPage = 2
      ..pageError = PlatformException(code: 'permission-denied');
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      importOnOpen: true,
    );
    expect(
      _container(tester).read(importControllerProvider),
      isA<ImportPermissionMissing>(),
    );
    expect(await _ledger(tester, engine), hasLength(5));
    expect(find.text('SMS access is off'), findsOneWidget);
  });

  shellTest('permanently denied shows Open settings', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(
      permission: SmsPermissionStateMsg.permanentlyDenied,
    );
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      initialLocation: '/onboarding/sms',
    );
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Allow SMS access'), findsNothing);
    expect(
      find.textContaining('will not show the prompt again'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(InkWell, 'Open settings'));
    await tester.pumpAndSettle();
    expect(host.settingsOpened, 1);
    expect(host.requests, 0);
  });

  shellTest('granting in settings sets the flag and the page moves on', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi(
      permission: SmsPermissionStateMsg.permanentlyDenied,
      inbox: sampleInbox(),
    );
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding/sms',
    );
    expect(find.text('Open settings'), findsOneWidget);
    expect(await readOnboarded(keys), isFalse);

    // The user grants in system settings and comes back.
    host.permission = SmsPermissionStateMsg.granted;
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
    await tester.pumpAndSettle();
    expect(find.byType(ImportPage), findsOneWidget);
    expect(await readOnboarded(keys), isFalse);
    expect(host.requests, 0);
  });

  shellTest('back from the disclosure returns to Welcome, no consent', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    final host = _fresh();
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding',
    );
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WelcomePage), findsOneWidget);
    expect(host.requests, 0);
    expect(await readOnboarded(keys), isFalse);
  });

  shellTest('Not now still reaches Home when the flag cannot be saved', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      host: _fresh(),
      keys: _BrokenWrites(),
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding/sms',
    );
    await tester.tap(_notNow);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('Welcome Continue on iPhone reaches Home when the flag fails', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      host: FakeHostApi(),
      keys: _BrokenWrites(),
      platform: TargetPlatform.iOS,
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding',
    );
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
  });

  shellTest('declining the prompt keeps the page and explains', (tester) async {
    final engine = await openEngine(tester);
    final host = _fresh()..requestResult = SmsPermissionStateMsg.denied;
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      smsGranted: null,
      initialLocation: '/onboarding/sms',
    );
    await tester.tap(_allow);
    await tester.pumpAndSettle();
    expect(find.byType(SmsDisclosurePage), findsOneWidget);
    expect(find.textContaining('SMS access was not granted'), findsOneWidget);
    expect(_allow, findsOneWidget);
    expect(await readOnboarded(keys), isFalse);

    // The second refusal is final: Android stops showing the prompt.
    host.requestResult = SmsPermissionStateMsg.permanentlyDenied;
    await tester.tap(_allow);
    await tester.pumpAndSettle();
    expect(find.text('Open settings'), findsOneWidget);
    expect(host.requests, 2);
  });

  shellTest('a failed prompt shows a retry note', (tester) async {
    final engine = await openEngine(tester);
    final host = _ThrowingPrompt();
    await pumpApp(
      tester,
      engine,
      host: host,
      smsGranted: null,
      initialLocation: '/onboarding/sms',
    );
    await tester.tap(_allow);
    await tester.pumpAndSettle();
    expect(
      find.text('Could not ask for SMS access. Try again.'),
      findsOneWidget,
    );
    expect(_allow, findsOneWidget);
  });

  shellTest('an unreadable permission leaves the normal button', (
    tester,
  ) async {
    final engine = await openEngine(tester);
    await pumpApp(
      tester,
      engine,
      host: _ThrowingState(),
      smsGranted: null,
      initialLocation: '/onboarding/sms',
    );
    expect(_allow, findsOneWidget);
  });

  shellTest('iOS shows no SMS step', (tester) async {
    final engine = await openEngine(tester);
    final host = FakeHostApi();
    final keys = MemoryKeyStore();
    await pumpApp(
      tester,
      engine,
      host: host,
      keys: keys,
      platform: TargetPlatform.iOS,
      smsGranted: null,
      importOnOpen: true,
      initialLocation: '/onboarding',
    );
    expect(find.byType(WelcomePage), findsOneWidget);
    await tester.tap(_continue);
    await tester.pumpAndSettle();
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(SmsDisclosurePage), findsNothing);
    expect(
      find.text(
        'Add a payment by hand, link Gmail or import a bank statement to start.',
      ),
      findsOneWidget,
    );
    expect(host.calls, isEmpty);
    expect(await readOnboarded(keys), isTrue);
  });

  group('import page states', () {
    shellTest('a failed import offers a retry that recovers', (tester) async {
      final engine = await openEngine(tester);
      final host = FakeHostApi(inbox: sampleInbox())
        ..failFromPage = 1
        ..pageError = PlatformException(code: 'query-failed');
      await pumpApp(
        tester,
        engine,
        host: host,
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('Reading stopped'), findsOneWidget);
      expect(find.textContaining('What was saved is kept'), findsOneWidget);
      host.failFromPage = null;
      await tester.tap(find.widgetWithText(InkWell, 'Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Reading finished'), findsOneWidget);
    });

    shellTest('missing permission goes back to the disclosure', (tester) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: _fresh(),
        smsGranted: null,
        importOnOpen: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('SMS access is off'), findsOneWidget);
      await tester.tap(_allow);
      await tester.pumpAndSettle();
      expect(find.byType(SmsDisclosurePage), findsOneWidget);
    });

    shellTest('reduced motion shows no spinner', (tester) async {
      final engine = await openEngine(tester);
      final release = Completer<void>();
      await pumpApp(
        tester,
        engine,
        host: FakeHostApi(inbox: sampleInbox())..hold = release.future,
        smsGranted: null,
        importOnOpen: true,
        reducedMotion: true,
        initialLocation: '/onboarding/import',
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
      release.complete();
      await tester.pumpAndSettle();
    });
  });

  group('layout', () {
    shellTest('the failed import page fits 320 dp at scale 2.0', (
      tester,
    ) async {
      final engine = await openEngine(tester);
      await pumpApp(
        tester,
        engine,
        host: FakeHostApi(inbox: sampleInbox())
          ..failFromPage = 1
          ..pageError = PlatformException(code: 'query-failed'),
        smsGranted: null,
        importOnOpen: true,
        size: smallPhone,
        textScale: 2,
        initialLocation: '/onboarding/import',
      );
      expect(find.text('Reading stopped'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    for (final dark in [true, false]) {
      for (final location in [
        '/onboarding',
        '/onboarding/sms',
        '/onboarding/import',
      ]) {
        shellTest('$location fits 320 dp at scale 2.0 (dark: $dark)', (
          tester,
        ) async {
          final engine = await openEngine(tester);
          await pumpApp(
            tester,
            engine,
            host: FakeHostApi(inbox: sampleInbox()),
            smsGranted: null,
            importOnOpen: true,
            dark: dark,
            size: smallPhone,
            textScale: 2,
            initialLocation: location,
          );
          expect(tester.takeException(), isNull);
          // The way forward is on screen without scrolling.
          final bottom = tester.getBottomLeft(find.byType(InkWell).last).dy;
          expect(bottom, lessThanOrEqualTo(smallPhone.height));
          expect(tester.takeException(), isNull);
        });
      }
    }
  });
}

class _ThrowingPrompt extends FakeHostApi {
  _ThrowingPrompt() : super(permission: SmsPermissionStateMsg.denied);

  @override
  Future<SmsPermissionStateMsg> requestSmsPermission() =>
      throw PlatformException(code: 'channel-error');
}

class _ThrowingState extends FakeHostApi {
  @override
  Future<SmsPermissionStateMsg> smsPermissionState() =>
      throw PlatformException(code: 'channel-error');
}

class _BrokenWrites extends MemoryKeyStore {
  @override
  Future<void> write(String name, List<int> value) =>
      throw PlatformException(code: 'keystore-error');
}

class _Rescanning extends ImportController {
  @override
  Future<void> start() async {}

  @override
  ImportStatus build() => const ImportRescanning(
    ImportProgress(
      scanned: 40,
      admitted: 3,
      parsed: 3,
      duplicates: 0,
      rejected: 0,
      unknown: 0,
      nonFinancial: 0,
      done: false,
    ),
  );
}
