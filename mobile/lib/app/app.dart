import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'package:go_router/go_router.dart';

import '../l10n/gen/app_localizations.dart';
import '../platform/contract.g.dart' show FincyHostApi;
import '../features/auth/sign_in_service.dart';
import '../features/lock/app_lock.dart';
import '../features/onboarding/notification_permission.dart';
import '../features/shell/fincy_snack.dart';
import '../features/profile/profile_providers.dart' show themeModeProvider;
import '../features/premium/premium_lifecycle.dart';
import 'auth/auth_redirect.dart';
import 'auth/auth_state.dart';
import 'auth/initial_auth.dart';
import 'bootstrap.dart';
import 'catch_up.dart';
import 'import_controller.dart';
import 'import_lifecycle.dart';
import 'key_store.dart';
import 'onboarding_flag.dart';
import 'providers.dart';
import 'routes.dart';
import 'scan_to_pay.dart';
import '../features/splits/pending_people.dart';
import 'router.dart';
import 'startup_error_app.dart';
import 'theme/fincy_theme.dart';
import '../widgets/read_glow.dart';

/// Opens the encrypted ledger and returns the running app, ready for
/// `runApp`. The platform lookups (key store, data directory, bundle asset)
/// are arguments so tests can fake them; the directory and the asset are
/// functions so a retry looks them up again. A failure at any step returns a
/// [StartupErrorApp] instead of throwing, so the launch never hangs on the
/// native splash.
Future<Widget> startApp({
  required KeyStore keys,
  required Future<Directory> Function() dataDir,
  required Future<String> Function() bundleJson,
  required Future<String> Function() merchantsJson,
  required FincyHostApi host,
  SignInService signIn = const UnavailableSignInService(),
  Authenticator authenticator = const UnavailableAuthenticator(),
  NotificationPermission notifications =
      const UnavailableNotificationPermission(),
  @visibleForTesting List<Override> overrides = const [],
}) async {
  Future<Widget> attempt({bool startOver = false}) async {
    try {
      return await _open(
        keys: keys,
        dataDir: await dataDir(),
        bundleJson: await bundleJson(),
        merchantsJson: await merchantsJson(),
        host: host,
        startOver: startOver,
        signIn: signIn,
        authenticator: authenticator,
        notifications: notifications,
        overrides: overrides,
      );
    } on Object catch (e) {
      // The error is never shown or logged: the text may carry paths or key
      // material. Only its kind picks the screen.
      return StartupErrorApp(
        keyStoreFailed: e is KeyStoreUnavailable,
        retry: attempt,
        startFresh: () => attempt(startOver: true),
      );
    }
  }

  return attempt();
}

Future<Widget> _open({
  required KeyStore keys,
  required Directory dataDir,
  required String bundleJson,
  required String merchantsJson,
  required FincyHostApi host,
  required bool startOver,
  required SignInService signIn,
  required Authenticator authenticator,
  required NotificationPermission notifications,
  required List<Override> overrides,
}) async {
  final start = await bootstrap(
    keys: keys,
    dataDir: dataDir,
    bundleJson: bundleJson,
    merchantsJson: merchantsJson,
    host: host,
    startOver: startOver,
  );
  final onboarded = await readOnboarded(keys);
  // The Keychain survives a reinstall: a first run starts without anyone's
  // leftover pending people.
  if (!onboarded) await wipePendingPeople(keys);
  // Made by hand (not a ProviderScope) so the router's AuthRouting can listen
  // to it. It lives for the whole process on purpose: nothing outlives the
  // app, and the OS ends the process, so it is never disposed.
  final container = ProviderContainer(
    overrides: [
      engineProvider.overrideWithValue(start.engine),
      keyStoreProvider.overrideWithValue(keys),
      hostApiProvider.overrideWithValue(host),
      signInServiceProvider.overrideWithValue(signIn),
      authenticatorProvider.overrideWithValue(authenticator),
      notificationPermissionProvider.overrideWithValue(notifications),
      initialAuthStateProvider.overrideWithValue(await initialAuthState(keys)),
      initialAppLockProvider.overrideWithValue(await readAppLock(keys)),
      initialScanToPayProvider.overrideWithValue(await readScanToPay(keys)),
      ...overrides,
    ],
  );
  // Opened from a scan entry point: start on the scanner, never on
  // Home first. Flutter's own deep linking is off (manifest and Info.plist),
  // so this is the only way a launch reaches the scan route.
  // The flag is read either way so a stale one is cleared; with scan off the
  // launch route is dropped and the app starts on Home.
  final launch = await consumeScanLaunch(container.read(upiHandoffProvider));
  final scanAvailable = container.read(scanToPayAvailableProvider);
  return UncontrolledProviderScope(
    container: container,
    child: ImportLifecycle(
      child: LockLifecycle(
        child: FincyApp(
          startedFresh: start.startedFresh,
          router: createRouter(
            initialLocation: (scanAvailable ? launch : null) ?? Routes.home,
            auth: AuthRouting(container),
          ),
        ),
      ),
    ),
  );
}

/// The app: theme follows the Settings choice, routes from [createRouter]. With
/// [startedFresh] it shows a one-time notice that the saved data could not be
/// opened.
class FincyApp extends ConsumerStatefulWidget {
  const FincyApp({super.key, this.router, this.startedFresh = false});

  /// For tests that start on another route; the app owns its own otherwise.
  final GoRouter? router;
  final bool startedFresh;

  @override
  ConsumerState<FincyApp> createState() => _FincyAppState();
}

class _FincyAppState extends ConsumerState<FincyApp>
    with WidgetsBindingObserver {
  late final GoRouter _router = widget.router ?? createRouter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.router == null) _router.dispose();
    super.dispose();
  }

  /// A scan entry point that finds the app already running brings it
  /// back to the front: open the scanner there. `go` leaves nothing under it.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_openScanIfLaunched());
  }

  Future<void> _openScanIfLaunched() async {
    final route = await consumeScanLaunch(ref.read(upiHandoffProvider));
    final available = ref.read(scanToPayAvailableProvider);
    if (available && route != null && mounted) _router.go(route);
  }

  @override
  Widget build(BuildContext context) {
    // Keeps `CustomCategories` current, and rebuilds the app on a rename.
    ref.watch(customCategoriesProvider);
    return _app();
  }

  Widget _app() => MaterialApp.router(
    routerConfig: _router,
    onGenerateTitle: (context) => AppLocalizations.of(context).appName,
    theme: FincyTheme.light(),
    darkTheme: FincyTheme.dark(),
    themeMode: ref.watch(themeModeProvider),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, child) => _FreshStartNotice(
      show: widget.startedFresh,
      child: PremiumLifecycle(child: _ReadGlowLayer(child: child!)),
    ),
  );
}

/// The progress glow (#115) over every tab and pushed page, just under the
/// status bar, while a message read is going.
class _ReadGlowLayer extends ConsumerWidget {
  const _ReadGlowLayer({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Stack(
    children: [
      child,
      Positioned(
        top: MediaQuery.paddingOf(context).top,
        left: 0,
        right: 0,
        child: ReadGlow(
          visible: ref.watch(readGoingProvider),
          label: AppLocalizations.of(context).readGlowUpdating,
          animate: ref.watch(ambientMotionProvider),
        ),
      ),
    ],
  );
}

class _FreshStartNotice extends StatefulWidget {
  const _FreshStartNotice({required this.show, required this.child});

  final bool show;
  final Widget child;

  @override
  State<_FreshStartNotice> createState() => _FreshStartNoticeState();
}

class _FreshStartNoticeState extends State<_FreshStartNotice> {
  @override
  void initState() {
    super.initState();
    if (!widget.show) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showFincySnack(
        ScaffoldMessenger.of(context),
        AppLocalizations.of(context).freshStartNotice,
        showClose: true,
        duration: const Duration(seconds: 10),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
