import 'package:fincy/widgets/fincy_toggle.dart';
import 'dart:async';

import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/app/providers.dart' show ambientMotionProvider;
import 'package:fincy/app/scan_to_pay.dart';
import 'package:fincy/features/home/home_page.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/lock/lock_page.dart';
import 'package:fincy/features/profile/profile_frame.dart';
import 'package:fincy/features/profile/settings_extra_pages.dart'
    show ScanSection;
import 'package:fincy/features/scan/gesture_guide_page.dart';
import 'package:fincy/features/shell/chooser.dart';
import 'package:fincy/features/scan/scan_camera.dart';
import 'package:fincy/features/scan/scan_page.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy/features/scan/scan_frame.dart';
import 'package:fincy/widgets/list_row.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../support/fake_host_api.dart';
import '../support/fake_scan_camera.dart';
import '../support/flow_harness.dart';
import '../support/memory_key_store.dart';
import '../support/pump_fincy.dart';
import '../support/shell_harness.dart';

const _hint = 'Point the camera at a UPI QR code. Your UPI app opens to pay.';
const _upi = 'upi://pay?pa=ravi.k@okbank&pn=Ravi%20K&mc=5411';

class _Rig {
  _Rig(this.flow, this.camera, this.host);
  final FlowApp flow;
  final FakeScanCamera camera;
  final FakeHostApi host;
}

Future<_Rig> _open(
  WidgetTester tester, {
  AuthState initial = const Ready(),
  FakeScanCamera? camera,
  FakeHostApi? host,
  MemoryKeyStore? keys,
  bool scanOn = true,
  bool available = true,
  double textScale = 1,
  bool dark = true,
  Size size = const Size(390, 844),
  TargetPlatform platform = TargetPlatform.android,
  String? route,
  FakeAuthenticator? authenticator,
}) async {
  final cam = camera ?? FakeScanCamera();
  final fakeHost = host ?? FakeHostApi();
  final flow = await pumpFlow(
    tester,
    initial: initial,
    host: fakeHost,
    keys: keys,
    textScale: textScale,
    dark: dark,
    size: size,
    platform: platform,
    authenticator: authenticator,
    overrides: [
      scanCameraFactoryProvider.overrideWithValue(() => cam),
      initialScanToPayProvider.overrideWithValue(scanOn),
      scanToPayAvailableProvider.overrideWithValue(available),
    ],
  );
  final rig = _Rig(flow, cam, fakeHost);
  if (route != null) await _go(tester, route);
  return rig;
}

Future<void> _go(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(Scaffold).first)).go(route);
  await tester.pumpAndSettle();
}

/// Lets database work started inside the test's fake-async zone finish: real
/// waits alternate with pumps, as each step is queued in the one zone and
/// runs in the other.
Future<void> _workThrough(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

/// Classifies, pumping meanwhile: the scan already started a classify on the
/// test's fake clock, and waiting for it inside `runAsync` never ends.
Future<void> _reclassify(WidgetTester tester, FincyEngine engine) async {
  var done = false;
  final classify = engine.reclassify().whenComplete(() => done = true);
  for (var i = 0; i < 20 && !done; i++) {
    await _workThrough(tester);
  }
  expect(done, isTrue);
  await classify;
}

/// Plays [raw] on the camera and lets the real database work finish.
Future<void> _see(WidgetTester tester, FakeScanCamera cam, String raw) async {
  cam.emit(raw);
  await _workThrough(tester);
  await tester.pumpAndSettle();
}

void main() {
  group('frame motion', () {
    Future<void> frame(
      WidgetTester tester, {
      required bool ambient,
      required bool reduced,
    }) => pumpFincy(
      tester,
      UncontrolledProviderScope(
        container: ProviderContainer(
          overrides: [ambientMotionProvider.overrideWithValue(ambient)],
        ),
        child: const Scaffold(body: ScanFrame()),
      ),
      disableAnimations: reduced,
      settle: false,
    );

    testWidgets('pulses slowly while motion is on', (tester) async {
      await frame(tester, ambient: true, reduced: false);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('is still under reduced motion', (tester) async {
      await frame(tester, ambient: true, reduced: true);
      expect(find.byType(ScanFrame), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('is still when ambient motion is off', (tester) async {
      await frame(tester, ambient: false, reduced: false);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('stops when motion is turned off while it runs', (
      tester,
    ) async {
      await frame(tester, ambient: true, reduced: false);
      expect(tester.hasRunningAnimations, isTrue);
      await frame(tester, ambient: true, reduced: true);
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  // The real camera must live as long as the scanner screen: freeing it early
  // left the preview on "Starting the camera" for good (2026-12-08, device).
  shellTest('the camera stays alive while the scanner is open', (tester) async {
    final rig = await _open(tester, route: Routes.scan);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ScanPage), findsOneWidget);
    expect(rig.camera.disposed, isFalse);

    await _go(tester, Routes.home);
    await tester.pump();
    expect(rig.camera.disposed, isTrue);
  });

  group('scanner', () {
    shellTest('a UPI QR is recorded and handed over unchanged, then closes', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [
          fixtureSms('kotak_upi_debit', receivedAt: DateTime.now().toUtc()),
        ],
      );
      final cam = FakeScanCamera();
      final host = FakeHostApi();
      await pumpFlow(
        tester,
        initial: const Ready(),
        host: host,
        engine: engine,
        overrides: [
          scanCameraFactoryProvider.overrideWithValue(() => cam),
          scanToPayAvailableProvider.overrideWithValue(true),
        ],
      );
      await _go(tester, Routes.scan);
      expect(find.byType(ScanPage), findsOneWidget);
      await _see(tester, cam, _upi);
      expect(host.upiUris, [_upi]);
      // The scan is remembered: the next classify gives the payment its
      // category.
      await _reclassify(tester, engine);
      await _workThrough(tester);
      final entry = (await tester.runAsync(
        () => engine.watchLedger().first,
      ))!.single;
      expect(entry.category, 'groceries');
      // Nothing under the scanner: closing it goes Home.
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(ScanPage), findsNothing);
    });

    shellTest('the UPI app opens even while the scan store is busy', (
      tester,
    ) async {
      final engine = await openEngine(
        tester,
        messages: [
          fixtureSms('kotak_upi_debit', receivedAt: DateTime.now().toUtc()),
        ],
      );
      final cam = FakeScanCamera();
      final host = FakeHostApi();
      await pumpFlow(
        tester,
        initial: const Ready(),
        host: host,
        engine: engine,
        overrides: [
          scanCameraFactoryProvider.overrideWithValue(() => cam),
          scanToPayAvailableProvider.overrideWithValue(true),
        ],
      );
      await _go(tester, Routes.scan);
      // A transaction that never ends holds every other statement back.
      late Completer<void> release;
      await tester.runAsync(() async {
        release = Completer<void>();
        unawaited(engine.database.transaction(() => release.future));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await _see(tester, cam, _upi);
      expect(host.upiUris, [_upi]);
      expect(find.byType(ScanPage), findsNothing);
      // Once the store is free the scan lands and a classify matches it.
      release.complete();
      await _workThrough(tester);
      await _reclassify(tester, engine);
      await _workThrough(tester);
      final rows = (await tester.runAsync(
        () => engine.database
            .customSelect('SELECT matched_txn_id FROM scan_intents')
            .get(),
      ))!;
      expect(rows.single.read<int?>('matched_txn_id'), isNotNull);
    });

    shellTest('a hand-off that throws says no UPI app, not "not UPI"', (
      tester,
    ) async {
      final r = await _open(tester, route: Routes.scan);
      r.host.upiFails = true;
      await _see(tester, r.camera, _upi);
      expect(find.text('No UPI app found'), findsOneWidget);
      expect(find.text("This isn't a UPI QR"), findsNothing);
      expect(find.byType(ScanPage), findsOneWidget);
    });

    shellTest('a code seen again within 3 s is handled once', (tester) async {
      final r = await _open(tester, route: Routes.scan);
      r.host.upiResult = OpenUpiResultMsg.noUpiApp;
      await _see(tester, r.camera, _upi);
      await _see(tester, r.camera, _upi);
      expect(r.host.upiUris, hasLength(1));
      expect(find.text('No UPI app found'), findsOneWidget);
      // The scanner stays.
      expect(find.byType(ScanPage), findsOneWidget);
    });

    shellTest('a code seen again after 3 s is handled again', (tester) async {
      var now = DateTime.utc(2026, 12, 8);
      final cam = FakeScanCamera();
      final host = FakeHostApi()..upiResult = OpenUpiResultMsg.noUpiApp;
      await pumpFlow(
        tester,
        initial: const Ready(),
        host: host,
        overrides: [
          scanCameraFactoryProvider.overrideWithValue(() => cam),
          scanToPayAvailableProvider.overrideWithValue(true),
          clockSourceProvider.overrideWithValue(() => now),
        ],
      );
      await _go(tester, Routes.scan);
      await _see(tester, cam, _upi);
      now = now.add(const Duration(seconds: 4));
      await _see(tester, cam, _upi);
      expect(host.upiUris, hasLength(2));
    });

    shellTest('a code that is not UPI says so and keeps scanning', (
      tester,
    ) async {
      final r = await _open(tester, route: Routes.scan);
      await _see(tester, r.camera, 'https://example.com/menu');
      expect(find.text("This isn't a UPI QR"), findsOneWidget);
      expect(r.host.upiUris, isEmpty);
      expect(find.byType(ScanPage), findsOneWidget);
    });

    shellTest('torch and gallery buttons are there; the torch toggles', (
      tester,
    ) async {
      final r = await _open(tester, route: Routes.scan);
      expect(find.text('Pick from gallery'), findsOneWidget);
      await tester.tap(find.byTooltip('Turn torch on'));
      await tester.pumpAndSettle();
      expect(r.camera.torchToggles, 1);
      expect(find.byTooltip('Turn torch off'), findsOneWidget);
    });

    shellTest('the preview fills the screen, under the status bar', (
      tester,
    ) async {
      await _open(tester, route: Routes.scan);
      final screen = tester.getRect(find.byType(Scaffold).last);
      expect(tester.getRect(find.byKey(const ValueKey('preview'))), screen);
      // Floating controls: back top left, torch top right, gallery bottom.
      final back = tester.getRect(find.byType(BackButton));
      final torch = tester.getRect(find.byTooltip('Turn torch on'));
      final gallery = tester.getRect(find.text('Pick from gallery'));
      expect(back.center.dx, lessThan(screen.center.dx));
      expect(torch.center.dx, greaterThan(screen.center.dx));
      expect(back.top, lessThan(screen.height / 4));
      expect(gallery.center.dy, greaterThan(screen.height * 3 / 4));
      expect(find.text(_hint), findsOneWidget);
    });

    shellTest('the aiming frame is 70% of the short side and centred', (
      tester,
    ) async {
      await _open(tester, route: Routes.scan);
      final frame = find.byKey(const ValueKey('scan-frame'));
      expect(frame, findsOneWidget);
      final rect = ScanFrame.rectFor(tester.getSize(frame));
      expect(rect.width, closeTo(390 * 0.7, 0.01));
      expect(rect.center, tester.getRect(frame).center);
    });

    shellTest('the frame is not shown while the camera is not running', (
      tester,
    ) async {
      final cam = FakeScanCamera()..view = FakeView.denied;
      await _open(tester, camera: cam, route: Routes.scan);
      expect(find.byType(ScanFrame), findsNothing);
      // Back stays reachable.
      expect(find.byType(BackButton), findsOneWidget);
    });

    shellTest('a UPI read taps the phone at once; a non-UPI code does not', (
      tester,
    ) async {
      final taps = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            taps.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final r = await _open(tester, route: Routes.scan);
      await _see(tester, r.camera, 'https://example.com/menu');
      expect(taps, isEmpty);
      await _see(tester, r.camera, _upi);
      expect(taps, ['HapticFeedbackType.mediumImpact']);
    });

    shellTest('gallery: a picture with a UPI QR is handed over', (
      tester,
    ) async {
      final r = await _open(tester, route: Routes.scan);
      r.camera.gallery = [_upi];
      await tester.tap(find.text('Pick from gallery'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(r.host.upiUris, [_upi]);
    });

    shellTest('gallery: cancelled, empty and unreadable pictures', (
      tester,
    ) async {
      final r = await _open(tester, route: Routes.scan);
      await tester.tap(find.text('Pick from gallery'));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      r.camera.gallery = [];
      await tester.tap(find.text('Pick from gallery'));
      await tester.pumpAndSettle();
      expect(find.text('No QR code found in that picture'), findsOneWidget);
      r.camera.galleryFails = true;
      await tester.tap(find.text('Pick from gallery'));
      await tester.pumpAndSettle();
      expect(find.text("Couldn't read that picture"), findsOneWidget);
      expect(r.host.upiUris, isEmpty);
    });

    shellTest('a denied camera shows the permission state', (tester) async {
      final cam = FakeScanCamera()..view = FakeView.denied;
      final r = await _open(tester, camera: cam, route: Routes.scan);
      expect(find.text('Camera access is off'), findsOneWidget);
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      expect(r.host.settingsOpened, 1);
    });

    shellTest('a camera that will not start offers a retry', (tester) async {
      final cam = FakeScanCamera()..view = FakeView.failed;
      await _open(tester, camera: cam, route: Routes.scan);
      expect(find.text("The camera didn't start"), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(cam.restarts, 1);
    });

    shellTest('the camera starting shows the wait', (tester) async {
      final cam = FakeScanCamera()..view = FakeView.loading;
      await _open(tester, camera: cam, route: Routes.scan);
      expect(find.text('Starting the camera'), findsOneWidget);
    });

    for (final dark in [true, false]) {
      shellTest('200% text on a small phone, no overflow (dark: $dark)', (
        tester,
      ) async {
        await _open(
          tester,
          route: Routes.scan,
          textScale: 2,
          dark: dark,
          size: const Size(320, 568),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('Pick from gallery'), findsOneWidget);
        // The hint gives way at large text.
        expect(find.text(_hint), findsNothing);
      });
    }

    shellTest('switched off: the route says so, and turning on opens it', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await _open(tester, scanOn: false, keys: keys, route: Routes.scan);
      expect(find.text('Scan to pay is off'), findsOneWidget);
      await tester.tap(find.text('Turn on'));
      await tester.pumpAndSettle();
      expect(keys.values['scan_to_pay'], [1]);
      expect(find.text('Pick from gallery'), findsOneWidget);
    });
  });

  group('home entry', () {
    Finder inChooser(String text) =>
        find.descendant(of: find.byType(Chooser), matching: find.text(text));
    final plus = find.byKey(const ValueKey('nav-plus'));

    shellTest('the chooser offers Scan to pay and it opens the scanner', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      await tester.tap(inChooser('Scan to pay'));
      await tester.pumpAndSettle();
      expect(find.byType(ScanPage), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
    });

    shellTest('switched off, the chooser hides Scan to pay', (tester) async {
      await _open(tester, scanOn: false);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(inChooser('Add a payment'), findsOneWidget);
      expect(inChooser('Scan to pay'), findsNothing);
    });

    shellTest('the chooser fits 200% text on a small phone', (tester) async {
      await _open(tester, textScale: 2, size: const Size(320, 568));
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(inChooser('Scan to pay'), findsOneWidget);
    });
  });

  group('lock', () {
    shellTest('a locked app shows the scanner; closing lands on the lock', (
      tester,
    ) async {
      final r = await _open(
        tester,
        initial: const Locked(),
        authenticator: FakeAuthenticator(UnlockResult.failed),
        route: Routes.scan,
      );
      expect(find.byType(ScanPage), findsOneWidget);
      expect(r.flow.auth, isA<Locked>());
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.byType(ScanPage), findsNothing);
    });

    /// Home, then the scanner pushed from the chooser, then the app locks.
    /// The router has no auth redirect here: a pop does not re-run it either,
    /// so this is the state a pop must not turn into a view of Home.
    Future<(FakeScanCamera, FakeHostApi)> lockedUnderScanner(
      WidgetTester tester,
    ) async {
      final engine = await openEngine(tester);
      final cam = FakeScanCamera();
      final host = FakeHostApi();
      await pumpApp(
        tester,
        engine,
        reducedMotion: true,
        host: host,
        overrides: [
          scanCameraFactoryProvider.overrideWithValue(() => cam),
          scanToPayAvailableProvider.overrideWithValue(true),
          authenticatorProvider.overrideWithValue(
            FakeAuthenticator(UnlockResult.failed),
          ),
        ],
      );
      await tester.tap(find.byKey(const ValueKey('nav-plus')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(Chooser),
          matching: find.text('Scan to pay'),
        ),
      );
      await tester.pumpAndSettle();
      ProviderScope.containerOf(
        tester.element(find.byType(ScanPage)),
      ).read(authStateProvider.notifier).lock();
      await tester.pumpAndSettle();
      expect(find.byType(ScanPage), findsOneWidget);
      return (cam, host);
    }

    void expectLockNotHome() {
      expect(find.byType(LockPage), findsOneWidget);
      expect(find.byType(HomePage), findsNothing);
      expect(find.byType(ScanPage), findsNothing);
    }

    shellTest('closing a scanner pushed over Home goes to the lock', (
      tester,
    ) async {
      await lockedUnderScanner(tester);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expectLockNotHome();
    });

    shellTest('system back from a locked scanner goes to the lock', (
      tester,
    ) async {
      await lockedUnderScanner(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expectLockNotHome();
    });

    shellTest('a hand-off from a locked scanner closes into the lock', (
      tester,
    ) async {
      final (cam, host) = await lockedUnderScanner(tester);
      await _see(tester, cam, _upi);
      expect(host.upiUris, [_upi]);
      expectLockNotHome();
    });

    shellTest('a signed-out user gets sign-in, not the scanner', (
      tester,
    ) async {
      await _open(tester, initial: const SignedOut(), route: Routes.scan);
      expect(find.byType(ScanPage), findsNothing);
    });
  });

  group('launch route', () {
    shellTest('a resume with a pending scan launch opens the scanner', (
      tester,
    ) async {
      final host = FakeHostApi();
      await _open(tester, host: host);
      expect(find.byType(HomePage), findsOneWidget);
      host.launchRoute = '/scan';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(ScanPage), findsOneWidget);
    });

    shellTest('another route, none, or a failing host leaves the app', (
      tester,
    ) async {
      final host = FakeHostApi();
      await _open(tester, host: host);
      Future<void> resume() async {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }

      host.launchRoute = '/settings';
      await resume();
      await resume();
      host.launchFails = true;
      await resume();
      expect(find.byType(HomePage), findsOneWidget);
    });
  });

  group('switched off for the build (#92, #94)', () {
    final plus = find.byKey(const ValueKey('nav-plus'));

    shellTest('the chooser has no Scan action even with the user switch on', (
      tester,
    ) async {
      await _open(tester, available: false);
      await tester.tap(plus);
      await tester.pumpAndSettle();
      expect(find.byType(Chooser), findsOneWidget);
      expect(find.text('Scan to pay'), findsNothing);
    });

    shellTest('Settings has no Scan to pay section', (tester) async {
      await _open(tester, available: false, route: Routes.settings);
      await tester.scrollUntilVisible(
        find.text('Sign out'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Scan to pay'), findsNothing);
    });

    shellTest('/scan and /scan-guide go to Home', (tester) async {
      await _open(tester, available: false);
      await _go(tester, Routes.scan);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(ScanPage), findsNothing);
      await _go(tester, Routes.scanGuide);
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(GestureGuidePage), findsNothing);
    });

    shellTest('/settings/scan goes to Home; other sections stay', (
      tester,
    ) async {
      await _open(tester, available: false);
      await _go(tester, Routes.settingsOf('scan'));
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(ScanSection), findsNothing);
      await _go(tester, Routes.settingsOf('privacy'));
      expect(find.byType(HomePage), findsNothing);
    });

    shellTest('a resume with a pending /scan launch stays on Home', (
      tester,
    ) async {
      final host = FakeHostApi();
      await _open(tester, available: false, host: host);
      host.launchRoute = '/scan';
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.byType(HomePage), findsOneWidget);
      expect(find.byType(ScanPage), findsNothing);
    });
  });

  group('settings and guide', () {
    shellTest('the switch is saved and hides Scan to pay on Home', (
      tester,
    ) async {
      final keys = MemoryKeyStore();
      await _open(tester, keys: keys, route: Routes.settingsOf('scan'));
      final toggle = find.descendant(
        of: find.widgetWithText(SwitchRow, 'Scan to pay'),
        matching: find.byType(FincyToggle),
      );
      expect(tester.widget<FincyToggle>(toggle).value, isTrue);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(tester.widget<FincyToggle>(toggle).value, isFalse);
      expect(keys.values['scan_to_pay'], [0]);
    });

    test('a stored off, and an unreadable store, are read', () async {
      expect(await readScanToPay(MemoryKeyStore()), isTrue);
      final off = MemoryKeyStore()..values['scan_to_pay'] = [0];
      expect(await readScanToPay(off), isFalse);
      expect(await readScanToPay(_BrokenKeys()), isTrue);
    });

    shellTest('Settings lists Scan to pay; its section opens the guide', (
      tester,
    ) async {
      await _open(tester, route: Routes.settings);
      await tester.scrollUntilVisible(
        find.widgetWithText(ListRow, 'Scan to pay'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await _go(tester, Routes.settingsOf('scan'));
      await tester.tap(find.text('Set up a quick gesture'));
      await tester.pumpAndSettle();
      expect(find.byType(GestureGuidePage), findsOneWidget);
    });

    shellTest('an Android phone sees the Samsung, Nothing, Pixel and other '
        'steps', (tester) async {
      await _open(tester, route: Routes.scanGuide);
      expect(find.textContaining('Side button'), findsOneWidget);
      expect(find.textContaining('Double press power button'), findsOneWidget);
      expect(find.textContaining('can only open the camera'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('swipe down twice'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('Back Tap'), findsNothing);
    });

    shellTest('an iPhone sees Back Tap and the Action button only', (
      tester,
    ) async {
      await _open(
        tester,
        route: Routes.scanGuide,
        platform: TargetPlatform.iOS,
      );
      expect(find.textContaining('Back Tap'), findsOneWidget);
      expect(find.textContaining('Side button'), findsNothing);
    });

    shellTest('the guide fits 200% text on a small phone', (tester) async {
      await _open(
        tester,
        route: Routes.scanGuide,
        textScale: 2,
        dark: false,
        size: const Size(320, 568),
      );
      expect(tester.takeException(), isNull);
    });
  });
}

class _BrokenKeys implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('x');

  @override
  Future<void> write(String name, List<int> value) async {}
}
