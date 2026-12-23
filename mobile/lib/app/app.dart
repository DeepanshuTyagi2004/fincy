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
import '../features/alerts/payment_popup.dart';
import '../features/alerts/receive_sms.dart';
import '../features/lock/app_lock.dart';
import '../features/lock/privacy_cover.dart';
import '../features/onboarding/notification_permission.dart';
import '../features/shell/fincy_snack.dart';
import '../features/splits/split_detail_sheet.dart' show showSplitDetail;
import '../features/profile/profile_providers.dart' show themeModeProvider;
import '../features/premium/premium_lifecycle.dart';
import 'auth/auth_redirect.dart';
import 'bootstrap.dart' show KeyStoreUnavailable;
import 'engine_container.dart';
import 'catch_up.dart';
import 'auth/auth_state.dart';
import 'dealt.dart';
import 'import_controller.dart' show smsPermissionGrantedProvider;
import 'import_lifecycle.dart';
import 'key_store.dart';
import 'providers.dart';
import 'routes.dart';
import 'popup_launch.dart';
import 'push.dart';
import 'scan_to_pay.dart';
import 'router.dart';
import 'tab_order.dart';
import 'startup_error_app.dart';
import 'theme/fincy_theme.dart';
import '../widgets/paper_grain.dart';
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
  required Future<String> Function() shopWordsJson,
  required FincyHostApi host,
  SignInService signIn = const UnavailableSignInService(),
  Authenticator authenticator = const UnavailableAuthenticator(),
  NotificationPermission notifications =
      const UnavailableNotificationPermission(),
  PushMessaging push = const UnavailablePushMessaging(),
  @visibleForTesting List<Override> overrides = const [],
}) async {
  Future<Widget> attempt({bool startOver = false}) async {
    try {
      return await _open(
        keys: keys,
        dataDir: await dataDir(),
        bundleJson: await bundleJson(),
        merchantsJson: await merchantsJson(),
        shopWordsJson: await shopWordsJson(),
        host: host,
        startOver: startOver,
        signIn: signIn,
        authenticator: authenticator,
        notifications: notifications,
        push: push,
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
  required String shopWordsJson,
  required FincyHostApi host,
  required bool startOver,
  required SignInService signIn,
  required Authenticator authenticator,
  required NotificationPermission notifications,
  required PushMessaging push,
  required List<Override> overrides,
}) async {
  final opened = await openContainer(
    keys: keys,
    dataDir: dataDir,
    bundleJson: bundleJson,
    merchantsJson: merchantsJson,
    shopWordsJson: shopWordsJson,
    host: host,
    startOver: startOver,
    signIn: signIn,
    authenticator: authenticator,
    notifications: notifications,
    push: push,
    overrides: overrides,
  );
  final container = opened.container;
  // Opened from a scan entry point: start on the scanner, never on
  // Home first. Flutter's own deep linking is off (manifest and Info.plist),
  // so this is the only way a launch reaches the scan route.
  // The flag is read either way so a stale one is cleared; with scan off the
  // launch route is dropped and the app starts on Home.
  final launch = await consumeLaunch(container.read(upiHandoffProvider));
  final scanAvailable = container.read(scanToPayAvailableProvider);
  return UncontrolledProviderScope(
    container: container,
    child: ImportLifecycle(
      child: LockLifecycle(
        child: FincyApp(
          startedFresh: opened.startedFresh,
          // A payment alert's button or body, or the popup's paywall button:
          // opened over Home once the app is up. The route may also arrive
          // after this read (a cold launch from the tap); the resume below
          // picks it up then.
          initialLaunch: launch == Routes.scan ? null : launch,
          router: createRouter(
            initialLocation:
                (scanAvailable && launch == Routes.scan ? launch : null) ??
                // The first tab in the order chosen in Settings.
                await firstTabPath(container),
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
  const FincyApp({
    super.key,
    this.router,
    this.startedFresh = false,
    this.initialLaunch,
  });

  /// For tests that start on another route; the app owns its own otherwise.
  final GoRouter? router;
  final bool startedFresh;

  /// A launch route to follow over the first screen (see [consumeLaunch]),
  /// other than the scanner, which is the start location.
  final String? initialLaunch;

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
    final launch = widget.initialLaunch;
    if (launch != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _follow(launch));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _askReceiveSms());
    final push = ref.read(pushServiceProvider);
    push.ui = _AppPushUi(_router, () => mounted, _whenUnlocked);
    final auth = ref.read(authStateProvider);
    if (auth is Ready) {
      unawaited(push.start());
      unawaited(push.refreshShares());
    }
    // A tap that found no session is nobody's: read it away, or it would open
    // for whoever signs in next.
    if (auth is SignedOut) {
      ref.read(pushMessagingProvider).initialMessage().ignore();
    }
  }

  /// The latest tapped target that found the app behind the lock.
  VoidCallback? _held;

  /// The one gate for what a notification tap opens: runs [open] now when the
  /// app is unlocked, else holds it until it is. A resume decides the lock, so
  /// a tap that lands before it waits as well. Signed out drops it.
  void _whenUnlocked(VoidCallback open) {
    final auth = ref.read(authStateProvider);
    if (auth is SignedOut) return;
    final shown = WidgetsBinding.instance.lifecycleState;
    if (auth is Ready &&
        (shown == null || shown == AppLifecycleState.resumed)) {
      _held = null;
      open();
    } else {
      _held = open;
    }
  }

  /// After the next frame, when the router has left the lock screen.
  void _releaseHeld() {
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        final held = _held;
        if (held != null && mounted) _whenUnlocked(held);
      })
      ..ensureVisualUpdate();
  }

  bool _askingReceiveSms = false;

  /// Once, for an install that had READ_SMS before the payment alerts: shows
  /// the disclosure for RECEIVE_SMS, then asks. It runs again when Ready or
  /// the SMS permission becomes known; the stored flag keeps it to one ask.
  Future<void> _askReceiveSms() async {
    if (_askingReceiveSms) return;
    _askingReceiveSms = true;
    try {
      final prompt = ref.read(receiveSmsPromptProvider);
      if (!await prompt.dueAtOpen() || !mounted) return;
      final context = _router.routerDelegate.navigatorKey.currentContext;
      // The navigator's own context, read after the awaits above, is live.
      // ignore: use_build_context_synchronously
      if (context != null) await prompt.discloseAndRequest(context);
    } on Object {
      // Nothing to tell the user: the switch in Settings asks again.
    } finally {
      _askingReceiveSms = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.router == null) _router.dispose();
    super.dispose();
  }

  /// An entry point that finds the app already running brings it back to the
  /// front: open the scanner there (`go` leaves nothing under it), or follow
  /// the route of a payment alert.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The popup over other apps deals colours in its own engine: read them
    // again, so a payment has the same one here.
    ref.invalidate(dealDeckProvider);
    _releaseHeld();
    unawaited(_openLaunched());
    if (ref.read(authStateProvider) is Ready) {
      unawaited(ref.read(pushServiceProvider).refreshShares());
    }
  }

  Future<void> _openLaunched() async {
    final route = await consumeLaunch(ref.read(upiHandoffProvider));
    if (route != null && mounted) _follow(route);
  }

  void _follow(String route) {
    final popup = parsePopupRoute(route);
    // Signed out, the popup shows only its sign-in note, never a payment.
    if (popup != null && ref.read(authStateProvider) is SignedOut) {
      return _showPopup(popup);
    }
    if (popup != null) return _whenUnlocked(() => _showPopup(popup));
    if (route == Routes.scan) {
      if (ref.read(scanToPayAvailableProvider)) _router.go(route);
      return;
    }
    // A payment's page or the paywall, on top of where the user is.
    _whenUnlocked(() => unawaited(_router.push<void>(route)));
  }

  bool _popupOpen = false;

  /// The payment popup over whatever screen is up (the iOS action tap; Android
  /// has its own activity). Closing, or asking for the paywall, ends it.
  void _showPopup(PopupLaunch launch) {
    final navigator = _router.routerDelegate.navigatorKey.currentState;
    final context = _router.routerDelegate.navigatorKey.currentContext;
    if (_popupOpen || !mounted || navigator == null || context == null) return;
    _popupOpen = true;
    late final DialogRoute<void> route;
    void close() {
      if (route.isActive) navigator.removeRoute(route);
    }

    route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      // The popup draws its own scrim.
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (_) => PaymentPopup(
        txnId: launch.txnId,
        action: launch.action,
        onClose: close,
        onOpenApp: (to) {
          // Already in the app: only the paywall is somewhere else to go.
          if (to == Routes.paywall) _router.push(to);
        },
      ),
    );
    unawaited(navigator.push(route).whenComplete(() => _popupOpen = false));
  }

  @override
  Widget build(BuildContext context) {
    // Keeps `CustomCategories` and `CustomSubcategories` current, and rebuilds
    // the app on a rename.
    ref
      ..watch(customCategoriesProvider)
      ..watch(customSubcategoriesProvider);
    ref.listen(authStateProvider, (prev, next) {
      if (next is SignedOut) _held = null;
      if (next is Ready && prev is! Ready) {
        _releaseHeld();
        unawaited(_askReceiveSms());
        unawaited(ref.read(pushServiceProvider).start());
        unawaited(ref.read(pushServiceProvider).refreshShares());
      }
      // Any way out (own, forced, account delete): no session to call with, so
      // only the local token goes; the explicit sign-out did its server call.
      if (next is SignedOut && prev is! SignedOut) {
        unawaited(ref.read(pushServiceProvider).reset());
      }
    });
    ref.listen(smsPermissionGrantedProvider, (prev, next) {
      if (next == true && prev != true) unawaited(_askReceiveSms());
    });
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
    builder: (context, child) => PrivacyCover(
      child: _FreshStartNotice(
        show: widget.startedFresh,
        child: PaperGrain(
          child: PremiumLifecycle(child: _ReadGlowLayer(child: child!)),
        ),
      ),
    ),
  );
}

/// Where a split push lands: a snack over the screen in use, or a route (and
/// a split's detail over it) for a tap. Neither shows over the lock.
class _AppPushUi implements PushUi {
  _AppPushUi(this._router, this._mounted, this._whenUnlocked);

  final GoRouter _router;
  final bool Function() _mounted;
  final void Function(VoidCallback open) _whenUnlocked;

  BuildContext? get _context =>
      _router.routerDelegate.navigatorKey.currentContext;

  @override
  void showBody(String body) {
    final context = _context;
    if (context == null || !_mounted()) return;
    // The text names people and amounts.
    if (ProviderScope.containerOf(context).read(authStateProvider) is! Ready) {
      return;
    }
    showFincySnack(ScaffoldMessenger.of(context), body);
  }

  @override
  void open(String route, {String? splitId}) {
    // After the next frame: on a cold start the router and navigator are not
    // up yet.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (_mounted()) _whenUnlocked(() => _go(route, splitId));
      })
      ..ensureVisualUpdate();
  }

  void _go(String route, String? splitId) {
    if (route == Routes.splits) {
      _router.go(route);
    } else {
      unawaited(_router.push<void>(route));
    }
    if (splitId != null) _detail(splitId, retry: true);
  }

  void _detail(String splitId, {required bool retry}) => openDetailWhenReady(
    context: () => _context,
    mounted: _mounted,
    splitId: splitId,
    open: (context, id) => unawaited(showSplitDetail(context, id)),
    retry: retry,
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
