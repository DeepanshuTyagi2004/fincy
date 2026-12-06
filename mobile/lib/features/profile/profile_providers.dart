import 'dart:convert';

import 'package:fincy_engine/fincy_engine.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart' show ThemeMode;

import '../../app/api/api_exception.dart';
import '../../app/api/api_providers.dart';
import '../../app/auth/auth_state.dart';
import '../../app/providers.dart';
import '../../app/theme/orb_tokens.dart';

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
    required this.registryOptIn,
  });

  factory UserProfile.fromJson(Object? json) {
    final m = json! as Map<String, Object?>;
    return UserProfile(
      name: m['name'] as String? ?? '',
      phone: m['phone'] as String?,
      email: m['email'] as String?,
      orbHue: OrbHue.values.asNameMap()[m['orbHue']] ?? OrbTokens.meHue,
      language: m['language'] as String? ?? 'en',
      registryOptIn: m['registryOptIn'] as bool? ?? false,
    );
  }

  final String name;
  final String? phone;
  final String? email;
  final OrbHue orbHue;
  final String language;
  final bool registryOptIn;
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

  Future<void> setRegistryOptIn(bool optIn) async {
    final json = await ref
        .read(apiClientProvider)
        .patch('/v1/me/registry-opt-in', body: {'optIn': optIn});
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

/// Chooses light or dark for Auto from the time (the IST-hour rule). The
/// clock task replaces this; until then Auto follows the system.
// TODO(integration): B7 overrides this with the IST-hour light/dark rule.
final autoThemeModeProvider = Provider<ThemeMode Function(DateTime)>(
  (ref) =>
      (_) => ThemeMode.system,
);

/// The `themeMode` the app should use. Integration: `FincyApp` watches it.
final themeModeProvider = Provider<ThemeMode>((ref) {
  return switch (ref.watch(themeChoiceProvider)) {
    ThemeChoice.system => ThemeMode.system,
    ThemeChoice.dark => ThemeMode.dark,
    ThemeChoice.light => ThemeMode.light,
    ThemeChoice.auto => ref.watch(autoThemeModeProvider)(
      ref.watch(nowProvider),
    ),
  };
});

/// The app lock switch in Settings. The lock task implements it (its
/// `appLockProvider`); integration overrides [appLockSettingsProvider].
abstract interface class AppLockSettings {
  /// False when the device cannot lock the app; Settings hides the row.
  bool get available;
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
}

class _NoAppLock implements AppLockSettings {
  const _NoAppLock();

  @override
  bool get available => false;

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<void> setEnabled(bool enabled) async {}
}

final appLockSettingsProvider = Provider<AppLockSettings>(
  (ref) => const _NoAppLock(),
);

/// A fresh Firebase ID token (the user signs in again if needed), for
/// deleting the account. The sign-in task implements it.
abstract interface class ReauthService {
  Future<String> freshIdToken();
}

final reauthServiceProvider = Provider<ReauthService>(
  (ref) => throw UnimplementedError('reauthServiceProvider must be overridden'),
);

/// The server deleted the account but this phone's data could not be cleared.
class DataNotCleared implements Exception {
  const DataNotCleared();
}

/// Sign out and delete account.
class AccountActions {
  AccountActions(this._ref);
  final Ref _ref;

  Future<void> signOut() async {
    await _ref.read(apiClientProvider).signOut();
    _ref.read(authStateProvider.notifier).signOut();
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
  /// screen can tell them ([DataNotCleared]) before [signOut].
  Future<void> deleteAccount() async {
    final token = await _ref.read(reauthServiceProvider).freshIdToken();
    await _ref
        .read(apiClientProvider)
        .delete('/v1/me', body: {'recentIdToken': token});
    try {
      await _ref.read(engineProvider).wipe();
    } on Object {
      throw const DataNotCleared();
    }
    await signOut();
  }
}

final accountActionsProvider = Provider<AccountActions>(AccountActions.new);
