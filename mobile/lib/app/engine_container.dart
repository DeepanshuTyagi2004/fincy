import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import '../features/lock/app_lock.dart';
import '../features/onboarding/notification_permission.dart';
import '../features/auth/sign_in_service.dart';
import '../features/splits/pending_people.dart';
import '../features/splits/split_snapshot.dart';
import '../platform/contract.g.dart' show FincyHostApi;
import 'auth/auth_state.dart';
import 'auth/initial_auth.dart';
import 'bootstrap.dart';
import 'import_controller.dart' show hostApiProvider;
import 'key_store.dart';
import 'ledger_writes.dart';
import 'onboarding_flag.dart';
import 'providers.dart';
import 'push.dart';
import 'scan_to_pay.dart';

/// The container [openContainer] made, and whether the ledger had to start
/// empty because the existing database could not be opened with its key.
class OpenedContainer {
  const OpenedContainer({required this.container, required this.startedFresh});

  final ProviderContainer container;
  final bool startedFresh;
}

/// Opens the encrypted ledger and a [ProviderContainer] on top of it: the one
/// bootstrap shared by the app, the headless background read and the popup.
///
/// Made by hand (not a ProviderScope) so the router's AuthRouting can listen
/// to it. It lives for the whole process on purpose: the OS ends the process,
/// so it is never disposed.
///
/// With [allowFreshStart] false (the popup and the background read) a missing
/// key or unreadable database throws instead of creating or replacing the
/// user's ledger; see [bootstrap].
///
/// With [headless] the app lock does not count: it covers the screen, and
/// nobody looks at one here, so a locked user is read as Ready and the
/// background read still runs.
Future<OpenedContainer> openContainer({
  required KeyStore keys,
  required Directory dataDir,
  required String bundleJson,
  required String merchantsJson,
  required String shopWordsJson,
  required FincyHostApi host,
  bool startOver = false,
  bool allowFreshStart = true,
  bool headless = false,
  SignInService signIn = const UnavailableSignInService(),
  Authenticator authenticator = const UnavailableAuthenticator(),
  NotificationPermission notifications =
      const UnavailableNotificationPermission(),
  PushMessaging push = const UnavailablePushMessaging(),
  List<Override> overrides = const [],
}) async {
  final start = await bootstrap(
    keys: keys,
    dataDir: dataDir,
    bundleJson: bundleJson,
    merchantsJson: merchantsJson,
    shopWordsJson: shopWordsJson,
    host: host,
    startOver: startOver,
    allowFreshStart: allowFreshStart,
  );
  // Only the app's own start says so (see [allowFreshStart]).
  if (allowFreshStart) await endInterruptedWipe(keys);
  final onboarded = await readOnboarded(keys);
  // The Keychain survives a reinstall: a first run starts without anyone's
  // leftover pending people. A background engine never does it: it may open
  // between a sign-out and the next sign-in, and must not touch what the
  // app owns.
  if (!onboarded && allowFreshStart) {
    await wipePendingPeople(keys);
    await wipeSplitSnapshots(keys);
  }
  var auth = await initialAuthState(keys);
  if (headless && auth is Locked) auth = const Ready();
  final container = ProviderContainer(
    overrides: [
      engineProvider.overrideWithValue(start.engine),
      keyStoreProvider.overrideWithValue(keys),
      hostApiProvider.overrideWithValue(host),
      signInServiceProvider.overrideWithValue(signIn),
      authenticatorProvider.overrideWithValue(authenticator),
      notificationPermissionProvider.overrideWithValue(notifications),
      pushMessagingProvider.overrideWithValue(push),
      initialAuthStateProvider.overrideWithValue(auth),
      initialAppLockProvider.overrideWithValue(await readAppLock(keys)),
      initialScanToPayProvider.overrideWithValue(await readScanToPay(keys)),
      ...overrides,
    ],
  );
  return OpenedContainer(
    container: container,
    startedFresh: start.startedFresh,
  );
}
