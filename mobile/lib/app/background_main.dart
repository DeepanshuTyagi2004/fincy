import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/sign_in_service.dart';
import '../features/lock/app_lock.dart';
import '../features/onboarding/notification_permission.dart';
import '../platform/contract.g.dart' show FincyEventsApi, FincyHostApi;
import 'engine_container.dart';
import 'key_store.dart';
import 'live_inbox.dart';

/// One background read: [CatchUp.background] (nothing unless the user is
/// Ready), then always `backgroundReadDone`, so the worker never waits for a
/// read that was skipped or failed. The body of every round the headless
/// engine runs.
Future<void> runBackgroundRead(ProviderContainer container) =>
    container.read(liveInboxProvider).readBackground();

/// The headless engine's whole run, behind the `fincyBackgroundMain`
/// entrypoint in `main.dart` (it needs the plugins, so it stays there): opens
/// the container, answers later rounds (`readInBackground`, `ledgerChanged`
/// from the worker) like the app does, then runs the first read, and returns
/// the container (null when the ledger cannot be opened: it still reports
/// done, the worker must not wait for it).
Future<ProviderContainer?> runBackgroundEntry({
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
}) async {
  final ProviderContainer container;
  try {
    container = (await openContainer(
      keys: keys,
      dataDir: await dataDir(),
      bundleJson: await bundleJson(),
      merchantsJson: await merchantsJson(),
      shopWordsJson: await shopWordsJson(),
      host: host,
      headless: true,
      allowFreshStart: false,
      signIn: signIn,
      authenticator: authenticator,
      notifications: notifications,
    )).container;
  } on Object {
    // The error text may carry paths or key material: never shown or logged.
    await host.backgroundReadDone();
    return null;
  }
  // First, so a round the worker sends during the first read is not lost.
  FincyEventsApi.setUp(container.read(liveInboxProvider));
  await runBackgroundRead(container);
  return container;
}
