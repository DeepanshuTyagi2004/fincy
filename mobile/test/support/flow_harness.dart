import 'dart:async';

import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/app.dart';
import 'package:fincy/app/auth/auth_redirect.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/import_controller.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/router.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/features/onboarding/notification_permission.dart';
import 'package:fincy/platform/contract.g.dart';
import 'package:fincy_engine/fincy_engine.dart' show FincyEngine;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import 'fake_api.dart';
import 'fake_host_api.dart';
import 'memory_key_store.dart';
import 'shell_harness.dart';

/// The sign-in providers, faked at the [SignInService] seam. Set the fields
/// before the action under test.
class FakeSignIn implements SignInService {
  bool truecallerOk = false;
  String? hint;
  bool hintThrows = false;
  bool availabilityThrows = false;
  SignInResult result = const SignInResult.firebase(
    'id-token',
    displayName: 'Asha',
  );

  /// Failures by method name: truecaller, send, confirm, google, apple.
  final fail = <String, SignInFailure>{};

  /// Waits before answering `confirm` and `google`, to hold a request.
  Completer<void>? hold;

  /// Waits before answering `sendCode`.
  Completer<void>? holdSend;

  void Function(SignInResult)? autoVerify;
  final sent = <String>[];
  final confirmed = <String>[];
  int calls = 0;

  Future<SignInResult> _answer(String method, [SignInResult? as]) async {
    calls++;
    await hold?.future;
    final f = fail[method];
    if (f != null) throw f;
    return as ?? result;
  }

  @override
  Future<bool> truecallerAvailable() async {
    if (availabilityThrows) throw StateError('x');
    return truecallerOk;
  }

  @override
  Future<SignInResult> truecaller() => _answer(
    'truecaller',
    const SignInResult.truecaller(
      authorizationCode: 'code',
      codeVerifier: 'verifier',
    ),
  );

  @override
  Future<String?> phoneHint() async {
    if (hintThrows) throw StateError('x');
    return hint;
  }

  @override
  Future<void> sendCode(
    String e164Phone, {
    required void Function(SignInResult result) onAutoVerified,
  }) async {
    sent.add(e164Phone);
    autoVerify = onAutoVerified;
    await holdSend?.future;
    final f = fail['send'];
    if (f != null) throw f;
  }

  @override
  Future<SignInResult> confirmCode(String code) {
    confirmed.add(code);
    return _answer('confirm');
  }

  @override
  Future<SignInResult> google() => _answer('google');

  @override
  Future<SignInResult> apple() => _answer('apple');

  /// What the reauth path reads: the current user's provider and the token a
  /// recent sign-in still holds.
  SignInProvider? provider;
  String? recentToken;

  @override
  Future<SignInProvider?> currentProvider() async => provider;

  @override
  Future<String?> recentIdToken() async => recentToken;

  int signOuts = 0;

  @override
  Future<void> signOut() async => signOuts++;
}

class FakeAuthenticator implements Authenticator {
  FakeAuthenticator([this.result = UnlockResult.success]);

  UnlockResult result;
  final reasons = <String>[];

  @override
  Future<UnlockResult> authenticate(String reason) async {
    reasons.add(reason);
    return result;
  }
}

class FakeNotifications implements NotificationPermission {
  int asked = 0;

  /// What [isGranted] answers.
  bool granted = true;

  @override
  Future<bool> request() async {
    asked++;
    return true;
  }

  @override
  Future<bool> isGranted() async => granted;
}

/// A body the fake backend answers sign-in with.
Map<String, Object?> signInReply({String name = '', bool isNew = true}) => {
  'accessToken': 'access',
  'refreshToken': 'refresh',
  'expiresIn': 900,
  'user': {'id': 'u1', 'name': name},
  'isNew': isNew,
};

/// The running app with the real router and auth routing on faked platform
/// edges.
class FlowApp {
  FlowApp(
    this.container,
    this.api,
    this.signIn,
    this.keys,
    this.lock,
    this.notifications,
    this.host,
  );

  final ProviderContainer container;
  final FakeApi api;
  final FakeSignIn signIn;
  final MemoryKeyStore keys;
  final FakeAuthenticator lock;
  final FakeNotifications notifications;
  final FakeHostApi host;

  AuthState get auth => container.read(authStateProvider);
}

Future<FlowApp> pumpFlow(
  WidgetTester tester, {
  AuthState initial = const SignedOut(),
  TargetPlatform platform = TargetPlatform.android,
  Size size = const Size(390, 844),
  double textScale = 1,
  bool dark = true,
  bool reducedMotion = true,
  MemoryKeyStore? keys,
  List<Override> overrides = const [],
  FakeSignIn? signIn,
  FakeHostApi? host,
  FakeAuthenticator? authenticator,
  FincyEngine? engine,
  Widget Function(Widget child)? wrap,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  tester.platformDispatcher
    ..textScaleFactorTestValue = textScale
    ..platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light
    ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
      disableAnimations: reducedMotion,
    );
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearAllTestValues();
  });
  final ledger = engine ?? await openEngine(tester);
  final api = FakeApi()
    ..on('POST', '/v1/auth/firebase', (_) => FakeReply(200, signInReply()))
    ..on('POST', '/v1/auth/truecaller', (_) => FakeReply(200, signInReply()))
    ..on('PATCH', '/v1/me', (_) => const FakeReply(200, {'id': 'u1'}));
  keys ??= MemoryKeyStore();
  final harness = ApiHarness(api, keys: keys);
  final fake = signIn ?? FakeSignIn();
  final lock = authenticator ?? FakeAuthenticator();
  final notifications = FakeNotifications();
  final fakeHost =
      host ??
      FakeHostApi(
        permission: SmsPermissionStateMsg.denied,
        inbox: sampleInbox(),
      );
  final container = ProviderContainer(
    overrides: [
      initialAuthStateProvider.overrideWithValue(initial),
      engineProvider.overrideWithValue(ledger),
      settledProvider.overrideWith((ref) => Stream.value(true)),
      keyStoreProvider.overrideWithValue(keys),
      apiClientProvider.overrideWithValue(harness.client),
      hostApiProvider.overrideWithValue(fakeHost),
      emptyReadRetriesProvider.overrideWithValue(const []),
      platformProvider.overrideWithValue(platform),
      signInServiceProvider.overrideWithValue(fake),
      authenticatorProvider.overrideWithValue(lock),
      notificationPermissionProvider.overrideWithValue(notifications),
      ambientMotionProvider.overrideWithValue(false),
      ...overrides,
    ],
  );
  ownedContainers.add(container);
  final auth = AuthRouting(container);
  addTearDown(auth.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: (wrap ?? (child) => child)(
        FincyApp(router: createRouter(auth: auth)),
      ),
    ),
  );
  // Orbs animate for ever unless motion is reduced.
  if (reducedMotion) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(seconds: 1));
  }
  return FlowApp(container, api, fake, keys, lock, notifications, fakeHost);
}
