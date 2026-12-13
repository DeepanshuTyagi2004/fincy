import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfrx/pdfrx.dart' show pdfrxFlutterInitialize;

import 'app/app.dart';
import 'app/background_main.dart';
import 'app/engine_container.dart';
import 'app/key_store.dart';
import 'app/popup_main.dart';
import 'app/firebase_push_messaging.dart';
import 'app/platform_services.dart';
import 'features/lock/device_authenticator.dart';
import 'platform/contract.g.dart' show FincyHostApi;

/// Platform glue only: the plugin lookups, then [startApp] (tested).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The statement import reads PDFs with pdfrx before any of its widgets.
  await pdfrxFlutterInitialize();
  runApp(
    await startApp(
      keys: const SecureKeyStore(),
      host: FincyHostApi(),
      signIn: PlatformSignInService(),
      authenticator: DeviceAuthenticator(),
      notifications: const PlatformNotificationPermission(),
      push: FirebasePushMessaging(),
      dataDir: getApplicationSupportDirectory,
      bundleJson: () => rootBundle.loadString('assets/parser/bundle.json'),
      merchantsJson: () =>
          rootBundle.loadString('assets/parser/merchants.json'),
      shopWordsJson: () =>
          rootBundle.loadString('assets/parser/shop_words.json'),
    ),
  );
}

/// The headless entrypoint the background worker starts (Dart name
/// `fincyBackgroundMain`, no arguments): one read, then it stays up for the
/// worker's later rounds. Platform glue only; [runBackgroundEntry] is tested.
@pragma('vm:entry-point')
Future<void> fincyBackgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  await runBackgroundEntry(
    keys: const SecureKeyStore(),
    host: FincyHostApi(),
    signIn: PlatformSignInService(),
    authenticator: DeviceAuthenticator(),
    notifications: const PlatformNotificationPermission(),
    dataDir: getApplicationSupportDirectory,
    bundleJson: () => rootBundle.loadString('assets/parser/bundle.json'),
    merchantsJson: () => rootBundle.loadString('assets/parser/merchants.json'),
    shopWordsJson: () => rootBundle.loadString('assets/parser/shop_words.json'),
  );
}

/// The popup entrypoint the Android `PopupActivity` starts (Dart name
/// `fincyPopupMain`, arguments `[txnId, action]`): the Split or Change popup
/// of a payment alert on its own engine. Platform glue only; [runPopupEntry]
/// is tested.
@pragma('vm:entry-point')
Future<void> fincyPopupMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final host = FincyHostApi();
  await runPopupEntry(
    args: args,
    host: host,
    open: () async => openContainer(
      keys: const SecureKeyStore(),
      dataDir: await getApplicationSupportDirectory(),
      bundleJson: await rootBundle.loadString('assets/parser/bundle.json'),
      merchantsJson: await rootBundle.loadString(
        'assets/parser/merchants.json',
      ),
      shopWordsJson: await rootBundle.loadString(
        'assets/parser/shop_words.json',
      ),
      host: host,
      allowFreshStart: false,
      signIn: PlatformSignInService(),
      authenticator: DeviceAuthenticator(),
      notifications: const PlatformNotificationPermission(),
    ),
  );
}
