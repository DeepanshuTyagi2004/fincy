import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'user_name.dart';

/// Keeps the engine's user name (used to spot transfers to oneself) in step
/// with [userNameProvider], and saves a known name for the next open. Watched
/// once, in the import lifecycle. An empty name is passed as null.
final engineUserNameProvider = Provider<void>((ref) {
  final engine = ref.watch(engineProvider);
  ref.listen(userNameProvider, (_, name) {
    if (name.isNotEmpty) unawaited(_save(ref, name));
    // A failed save must not escape as an unhandled error. Debug builds log
    // the error type only, never the name.
    unawaited(
      engine.setUserName(name.isEmpty ? null : name).catchError((Object e) {
        if (kDebugMode) debugPrint('setUserName failed: ${e.runtimeType}');
      }),
    );
  }, fireImmediately: true);
});

/// A failed save must not escape: the name still reaches the engine. Debug
/// builds log the error type only, never the name.
Future<void> _save(Ref ref, String name) async {
  try {
    await saveUserName(ref.read(keyStoreProvider), name);
  } on Object catch (e) {
    if (kDebugMode) debugPrint('saveUserName failed: ${e.runtimeType}');
  }
}
