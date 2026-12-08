import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'user_name.dart';

/// Keeps the engine's user name (used to spot transfers to oneself) in step
/// with [userNameProvider]. Watched once, in the import lifecycle. An empty
/// name is passed as null.
final engineUserNameProvider = Provider<void>((ref) {
  final engine = ref.watch(engineProvider);
  ref.listen(userNameProvider, (_, name) {
    // A failed save must not escape as an unhandled error. Debug builds log
    // the error type only, never the name.
    unawaited(
      engine.setUserName(name.isEmpty ? null : name).catchError((Object e) {
        if (kDebugMode) debugPrint('setUserName failed: ${e.runtimeType}');
      }),
    );
  }, fireImmediately: true);
});
