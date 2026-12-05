import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/key_store.dart';

/// Platform glue only: the plugin lookups, then [startApp] (tested).
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    await startApp(
      keys: const SecureKeyStore(),
      dataDir: await getApplicationSupportDirectory(),
      bundleJson: await rootBundle.loadString('assets/parser/bundle.json'),
    ),
  );
}
