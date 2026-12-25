import 'dart:convert';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart' show ThemeMode;

import '../../app/local_data.dart';
import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/clock.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';
import '../../app/push.dart';
import '../../app/theme/orb_tokens.dart';
import '../auth/sign_in_service.dart';
import '../lock/app_lock.dart';

/// A failed load shows its error state at once; Riverpod's automatic retry
/// would keep the screen on loading.
Duration? noRetry(int retryCount, Object error) => null;

/// True while a user is signed in. Providers that hold one user's data watch
/// it, so the next person to sign in on the same device starts clean.
final signedInProvider = Provider<bool>(
  (ref) => ref.watch(authStateProvider) is! SignedOut,
);

/// The signed-in user (`User` of the API contract).
class UserProfile {
  const UserProfile({
    required this.name,
    required this.phone,
    required this.email,
    required this.orbHue,
    required this.language,
    this.splitPush = true,
  });

  factory UserProfile.fromJson(Object? json) {
    final m = json! as Map<String, Object?>;
    return UserProfile(
      name: m['name'] as String? ?? '',
      phone: m['phone'] as String?,
      email: m['email'] as String?,
      orbHue: OrbHue.values.asNameMap()[m['orbHue']] ?? OrbTokens.meHue,
      language: m['language'] as String? ?? 'en',
      splitPush: m['splitPush'] as bool? ?? true,
    );
  }

  final String name;
  final String? phone;
  final String? email;
  final OrbHue orbHue;
  final String language;

  /// Whether the server sends split updates to this user's devices.
  final bool splitPush;
}

/// `GET/PATCH /v1/me`. No automatic retry: a failure shows the error state.
class ProfileNotifier extends AsyncNotifier<UserProfile> {
  @override
  Future<UserProfile> build() async {
    if (!ref.watch(signedInProvider)) throw const ApiException(401);
    return UserProfile.fromJson(
      await ref.watch(apiClientProvider).get('/v1/me'),
    );
  }

  /// Saves the given fields (`name`, `email`, `orbHue`, `language`).
  Future<void> save(Map<String, Object?> fields) async {
    final json = await ref
        .read(apiClientProvider)
        .patch('/v1/me', body: fields);
    state = AsyncData(UserProfile.fromJson(json));
  }
}

final profileProvider = AsyncNotifierProvider<ProfileNotifier, UserProfile>(
  ProfileNotifier.new,
  retry: noRetry,
);

/// `GET /v1/referrals/me`.
class Referral {
  const Referral({
    required this.code,
    required this.joined,
    required this.freeMonthsEarned,
  });

  final String code;
  final int joined;
  final int freeMonthsEarned;
}

final referralProvider = FutureProvider<Referral>((ref) async {
  if (!ref.watch(signedInProvider)) throw const ApiException(401);
  final m =
      await ref.watch(apiClientProvider).get('/v1/referrals/me')
          as Map<String, Object?>;
  return Referral(
    code: m['code']! as String,
    joined: m['joined']! as int,
    freeMonthsEarned: m['freeMonthsEarned']! as int,
  );
}, retry: noRetry);

/// The user's category rules; invalidate after a change.
final rulesProvider = FutureProvider<List<CategoryRule>>((ref) {
  ref.watch(signedInProvider);
  return ref.watch(engineProvider).rules();
}, retry: noRetry);

/// The overall monthly budget in paise; 0 when none is set.
final overallBudgetProvider = FutureProvider<int>((ref) async {
  ref.watch(signedInProvider);
  ref.watch(ledgerProvider);
  final all = await ref.watch(engineProvider).budgets();
  return all
      .where((b) => b.category == null)
      .fold<int>(0, (_, b) => b.monthlyLimit.value);
}, retry: noRetry);

/// The theme the user picked in Settings.
enum ThemeChoice { system, dark, light, auto }

const _themeKey = 'theme_choice';

class ThemeChoiceNotifier extends Notifier<ThemeChoice> {
  @override
  ThemeChoice build() {
    _load();
    return ThemeChoice.system;
  }

  Future<void> _load() async {
    List<int>? stored;
    try {
      stored = await ref.read(keyStoreProvider).read(_themeKey);
    } on Object {
      return;
    }
    final saved = stored == null
        ? null
        : ThemeChoice.values.asNameMap()[utf8.decode(stored)];
    if (saved != null && ref.mounted) state = saved;
  }

  Future<void> set(ThemeChoice choice) async {
    await ref.read(keyStoreProvider).write(_themeKey, utf8.encode(choice.name));
    state = choice;
  }
}

final themeChoiceProvider = NotifierProvider<ThemeChoiceNotifier, ThemeChoice>(
  ThemeChoiceNotifier.new,
);

/// The `themeMode` the app uses (`FincyApp` watches it). Auto is light from
/// 06:00 to 17:59 IST by the minute clock, which holds UTC instants.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return switch (ref.watch(themeChoiceProvider)) {
    ThemeChoice.system => ThemeMode.system,
    ThemeChoice.dark => ThemeMode.dark,
    ThemeChoice.light => ThemeMode.light,
    ThemeChoice.auto => autoThemeModeFor(
      ref.watch(clockProvider).value ?? ref.watch(clockSourceProvider)(),
    ),
  };
});

/// The app lock switch in Settings, backed by the lock task's
/// `appLockProvider`.
abstract interface class AppLockSettings {
  /// False when the device cannot lock the app; Settings hides the row.
  bool get available;
  Future<bool> isEnabled();

  /// Turning it on needs a successful device check first; throws when the
  /// lock did not end up as asked, so the switch stays where it was.
  Future<void> setEnabled(bool enabled);
}

/// Thrown when the device check did not pass, so the lock stayed off.
class AppLockNotEnabled implements Exception {
  const AppLockNotEnabled();
}

class _DeviceAppLock implements AppLockSettings {
  _DeviceAppLock(this._ref);
  final Ref _ref;

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async => _ref.read(appLockProvider);

  @override
  Future<void> setEnabled(bool enabled) async {
    final on = await _ref
        .read(appLockProvider.notifier)
        .set(enabled, reason: _lockReason);
    if (on != enabled) throw const AppLockNotEnabled();
  }
}

/// The text the phone shows when it asks to confirm turning the lock on.
const _lockReason = 'Confirm to turn on the app lock';

final appLockSettingsProvider = Provider<AppLockSettings>(_DeviceAppLock.new);

/// A fresh Firebase ID token (a recent sign-in of the user's own provider),
/// for deleting the account.
abstract interface class ReauthService {
  Future<String> freshIdToken();
}

/// The user signed in with Truecaller or a phone code that is too old to
/// count: they must verify with their phone number again.
class ReauthNeedsPhone implements Exception {
  const ReauthNeedsPhone();
}

/// Phone and Truecaller users have no provider sheet to reopen, and Google and
/// Apple users re-run theirs, which refreshes the sign-in time the server
/// checks.
class FirebaseReauth implements ReauthService {
  FirebaseReauth(this._service);
  final SignInService _service;

  @override
  Future<String> freshIdToken() async {
    final token = switch (await _service.currentProvider()) {
      SignInProvider.google => (await _service.google()).idToken,
      SignInProvider.apple => (await _service.apple()).idToken,
      SignInProvider.phone => await _service.recentIdToken(),
      null => null,
    };
    if (token == null) throw const ReauthNeedsPhone();
    return token;
  }
}

final reauthServiceProvider = Provider<ReauthService>(
  (ref) => FirebaseReauth(ref.watch(signInServiceProvider)),
);

/// The server deleted the account but this phone's data could not be cleared.
class DataNotCleared implements Exception {
  const DataNotCleared();
}

/// How [AccountActions.deleteAccount] ended.
enum DeleteOutcome {
  /// The server deleted the account and this phone is wiped.
  deleted,

  /// This phone is wiped; the server never said the account is deleted.
  unconfirmed,

  /// As [unconfirmed], and the phone's data could not be erased either.
  unconfirmedDataKept,
}

/// Sign out and delete account.
class AccountActions {
  AccountActions(this._ref);
  final Ref _ref;

  /// The user's own sign-out: erases this phone's ledger, budgets, rules,
  /// pending people and first-run flag (the sign-out screen warns first),
  /// then signs out. A wipe that fails leaves the user signed in.
  Future<void> signOut() async {
    await _wipeLocal();
    await leave();
  }

  /// Signs out without touching the ledger (the account was just deleted and
  /// the wipe is done, or the user chose to go on without it).
  Future<void> leave() async {
    // Before the session goes: the call needs it. Best effort.
    await _ref.read(pushServiceProvider).unregister();
    await _ref.read(apiClientProvider).signOut();
    // Also here, not only in the client's sign-out hook: the Firebase and
    // Google identity must be gone before the next person signs in.
    await _ref.read(signInServiceProvider).signOut();
    await clearOnboarded(_ref.read(keyStoreProvider));
    _ref.read(authStateProvider.notifier).signOut(wipeLocal: true);
  }

  Future<void> _wipeLocal() async {
    try {
      await wipeLocalData(_ref);
    } on LocalWipeFailed {
      throw const DataNotCleared();
    }
  }

  /// Revokes every session of the user on the server, then signs this device
  /// out. A failure leaves the user signed in.
  Future<void> signOutEverywhere() async {
    await _ref.read(apiClientProvider).post('/v1/auth/logout-all');
    await signOut();
  }

  /// Deletes the account on the server with a fresh ID token, and only then
  /// wipes the local ledger. Any failure before the server's answer leaves
  /// everything as it was. If the wipe fails the user stays signed in, so the
  /// screen can tell them ([DataNotCleared]) before [leave].
  ///
  /// A session the server refuses outright (an earlier try's answer may have
  /// been lost, or it was ended elsewhere) does not prove the account is gone.
  /// The user did confirm deleting everything, so this phone is still wiped and
  /// signed out, and the answer says the deletion is not confirmed.
  ///
  /// [verifiedToken] is the token of an in-app phone re-verify, for users the
  /// reauth service could not give one (phone and Truecaller sign-ins).
  Future<DeleteOutcome> deleteAccount({String? verifiedToken}) async {
    try {
      final token =
          verifiedToken ??
          await _ref.read(reauthServiceProvider).freshIdToken();
      await _ref
          .read(apiClientProvider)
          .delete('/v1/me', body: {'recentIdToken': token});
    } on Object catch (e) {
      if (e is ApiException && e.code == ApiException.sessionEnded) {
        var outcome = DeleteOutcome.unconfirmed;
        try {
          await _wipeLocal();
        } on DataNotCleared {
          outcome = DeleteOutcome.unconfirmedDataKept;
        }
        await leave();
        return outcome;
      }
      // The re-verify made a Firebase sign-in only for this delete.
      if (verifiedToken != null) {
        await _ref.read(signInServiceProvider).signOut();
      }
      rethrow;
    }
    await _wipeLocal();
    await leave();
    return DeleteOutcome.deleted;
  }
}

final accountActionsProvider = Provider<AccountActions>(AccountActions.new);
