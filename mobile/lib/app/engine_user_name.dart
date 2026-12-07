import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'providers.dart';
import 'user_name.dart';

/// Keeps the engine's user name (used to spot transfers to oneself) in step
/// with [userNameProvider]. Watched once, in the import lifecycle. An empty
/// name is passed as null.
final engineUserNameProvider = Provider<void>((ref) {
  final engine = ref.watch(engineProvider);
  ref.listen(userNameProvider, (_, name) {
    engine.setUserName(name.isEmpty ? null : name);
  }, fireImmediately: true);
});
