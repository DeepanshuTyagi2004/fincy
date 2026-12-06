import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/key_store.dart';
import '../../app/providers.dart';

const _lockKeyName = 'app_lock';

/// How long Fincy may stay in the background before it locks again.
const lockAfterBackground = Duration(minutes: 1);

/// Whether the app lock is on. A read that fails counts as off: the lock is
/// optional, and a locked-out user would be worse.
Future<bool> readAppLock(KeyStore keys) async {
  try {
    return (await keys.read(_lockKeyName))?.firstOrNull == 1;
  } on Object {
    return false;
  }
}

/// How an unlock attempt ended.
enum UnlockResult {
  success,

  /// The user did not pass, or closed the prompt.
  failed,

  /// The phone has no screen lock or biometric to ask: nothing to unlock with.
  unavailable,
}

/// Asks the phone to confirm the owner: biometric, with the device PIN,
/// pattern or password as the fallback. The platform boundary; tests fake it.
abstract interface class Authenticator {
  Future<UnlockResult> authenticate(String reason);
}

/// Used until the platform authenticator is provided: nothing to unlock with.
class UnavailableAuthenticator implements Authenticator {
  const UnavailableAuthenticator();

  @override
  Future<UnlockResult> authenticate(String reason) async =>
      UnlockResult.unavailable;
}

final authenticatorProvider = Provider<Authenticator>(
  (ref) => const UnavailableAuthenticator(),
);

/// Whether the lock is on at start. Overridden at start from storage.
final initialAppLockProvider = Provider<bool>((ref) => false);

/// The optional app lock, off by default. Settings reads and sets it:
/// `ref.read(appLockProvider.notifier).set(true)`.
final appLockProvider = NotifierProvider<AppLock, bool>(AppLock.new);

class AppLock extends Notifier<bool> {
  @override
  bool build() => ref.watch(initialAppLockProvider);

  /// Turning it on asks the phone first, so a user cannot lock themselves out
  /// of a phone that cannot unlock. Returns whether it is on afterwards.
  Future<bool> set(bool on, {required String reason}) async {
    if (on) {
      final result = await ref.read(authenticatorProvider).authenticate(reason);
      if (result != UnlockResult.success) return state;
    }
    state = on;
    try {
      await ref.read(keyStoreProvider).write(_lockKeyName, [on ? 1 : 0]);
    } on Object {
      // The choice holds for this run; the next start reads the old value.
    }
    return state;
  }
}

/// Set true while a flow that must stay reachable runs (data export, account
/// deletion), so the lock does not cover it. Those flows set it and clear it.
class LockSuspended extends Notifier<bool> {
  @override
  bool build() => false;

  void suspend(bool value) => state = value;
}

final lockSuspendedProvider = NotifierProvider<LockSuspended, bool>(
  LockSuspended.new,
);

/// The clock for the background timer. Overridden in tests.
final lockClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Locks a ready app that was in the background for [lockAfterBackground] or
/// longer, when the lock is on and no export or delete flow is running.
class LockLifecycle extends ConsumerStatefulWidget {
  const LockLifecycle({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<LockLifecycle> createState() => _LockLifecycleState();
}

class _LockLifecycleState extends ConsumerState<LockLifecycle>
    with WidgetsBindingObserver {
  DateTime? _since;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = ref.read(lockClockProvider)();
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _since ??= now;
      case AppLifecycleState.resumed:
        final since = _since;
        _since = null;
        // A clock set back while away counts as away too long.
        if (since != null &&
            (now.isBefore(since) ||
                now.difference(since) >= lockAfterBackground) &&
            ref.read(appLockProvider) &&
            !ref.read(lockSuspendedProvider) &&
            ref.read(authStateProvider) is Ready) {
          ref.read(authStateProvider.notifier).lock();
        }
      case AppLifecycleState.inactive || AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
