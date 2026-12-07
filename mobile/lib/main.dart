import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/key_store.dart';
import 'app/platform_services.dart';
import 'features/lock/device_authenticator.dart';
import 'platform/contract.g.dart' show FincyHostApi;

/// Platform glue only: the plugin lookups, then [startApp] (tested).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    await startApp(
      keys: const SecureKeyStore(),
      host: FincyHostApi(),
      signIn: PlatformSignInService(),
      authenticator: DeviceAuthenticator(),
      notifications: const PlatformNotificationPermission(),
      dataDir: getApplicationSupportDirectory,
      bundleJson: () => rootBundle.loadString('assets/parser/bundle.json'),
      merchantsJson: () =>
          rootBundle.loadString('assets/parser/merchants.json'),
    ),
  );
}
