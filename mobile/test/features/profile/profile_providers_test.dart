import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/clock.dart';
import 'package:fincy/app/user_name.dart';
import 'package:fincy/features/auth/sign_in_controller.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:fincy/features/lock/app_lock.dart';
import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/flow_harness.dart';
import '../../support/memory_key_store.dart';
import '../../support/profile_harness.dart';

class _Unreadable implements KeyStore {
  @override
  Future<List<int>?> read(String name) async => throw StateError('keychain');

  @override
  Future<void> write(String name, List<int> value) async {}
}

ProviderContainer _container(
  KeyStore keys, {
  List<Override> overrides = const [],
}) {
  final c = ProviderContainer(
    overrides: [
      keyStoreProvider.overrideWithValue(keys),
      nowProvider.overrideWithValue(DateTime.utc(2026, 12, 9, 6)),
      ...overrides,
    ],
  );
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('no automatic retry', () => expect(noRetry(0, 'x'), isNull));

  test('profile JSON: defaults for missing or unknown fields', () {
    final u = UserProfile.fromJson({'orbHue': 'nope'});
    expect(u.name, '');
    expect(u.phone, isNull);
    expect(u.email, isNull);
    expect(u.orbHue, OrbHue.violet);
    expect(u.language, 'en');
    expect(u.registryOptIn, isFalse);
    expect(UserProfile.fromJson(userJson(email: 'a@b.in')).email, 'a@b.in');
  });

  group('theme choice', () {
    test('starts on system and maps to the theme mode', () {
      final c = _container(MemoryKeyStore());
      expect(c.read(themeChoiceProvider), ThemeChoice.system);
      expect(c.read(themeModeProvider), ThemeMode.system);
    });

    test('set keeps the choice and the next run loads it', () async {
      final keys = MemoryKeyStore();
      final c = _container(keys);
      final n = c.read(themeChoiceProvider.notifier);
      await n.set(ThemeChoice.dark);
      expect(c.read(themeModeProvider), ThemeMode.dark);
      await n.set(ThemeChoice.light);
      expect(c.read(themeModeProvider), ThemeMode.light);
      final next = _container(keys);
      next.read(themeChoiceProvider);
      await Future<void>.delayed(Duration.zero);
      expect(next.read(themeChoiceProvider), ThemeChoice.light);
    });

    // Auto: light 06:00 to 17:59 IST; the clock holds UTC instants.
    for (final (utc, mode) in [
      (DateTime.utc(2026, 12, 9, 0, 29), ThemeMode.dark), // 05:59 IST
      (DateTime.utc(2026, 12, 9, 0, 30), ThemeMode.light), // 06:00 IST
      (DateTime.utc(2026, 12, 9, 12, 29), ThemeMode.light), // 17:59 IST
      (DateTime.utc(2026, 12, 9, 12, 30), ThemeMode.dark), // 18:00 IST
    ]) {
      test('Auto at $utc is $mode', () async {
        final c = _container(
          MemoryKeyStore(),
          overrides: [clockSourceProvider.overrideWithValue(() => utc)],
        );
        await c.read(themeChoiceProvider.notifier).set(ThemeChoice.auto);
        expect(c.read(themeModeProvider), mode);
        // Once the clock stream has emitted, it gives the same answer.
        c.listen(themeModeProvider, (_, _) {});
        await Future<void>.delayed(Duration.zero);
        expect(c.read(themeModeProvider), mode);
        c.dispose();
      });
    }

    test('an unreadable or unknown saved value keeps system', () async {
      final bad = _container(_Unreadable());
      bad.read(themeChoiceProvider);
      await Future<void>.delayed(Duration.zero);
      expect(bad.read(themeChoiceProvider), ThemeChoice.system);

      final keys = MemoryKeyStore()
        ..values['theme_choice'] = 'purple'.codeUnits;
      final odd = _container(keys);
      odd.read(themeChoiceProvider);
      await Future<void>.delayed(Duration.zero);
      expect(odd.read(themeChoiceProvider), ThemeChoice.system);
    });
  });

  group('app lock settings', () {
    ProviderContainer open(FakeAuthenticator auth, MemoryKeyStore keys) =>
        _container(
          keys,
          overrides: [
            authenticatorProvider.overrideWithValue(auth),
            initialAppLockProvider.overrideWithValue(false),
          ],
        );

    test('on after a successful device check', () async {
      final auth = FakeAuthenticator();
      final c = open(auth, MemoryKeyStore());
      final lock = c.read(appLockSettingsProvider);
      expect(lock.available, isTrue);
      expect(await lock.isEnabled(), isFalse);
      await lock.setEnabled(true);
      expect(auth.reasons, hasLength(1));
      expect(await lock.isEnabled(), isTrue);
      expect(c.read(appLockProvider), isTrue);
    });

    test('a failed check keeps it off and throws', () async {
      final auth = FakeAuthenticator(UnlockResult.failed);
      final c = open(auth, MemoryKeyStore());
      final lock = c.read(appLockSettingsProvider);
      await expectLater(
        lock.setEnabled(true),
        throwsA(isA<AppLockNotEnabled>()),
      );
      expect(await lock.isEnabled(), isFalse);
      expect(c.read(appLockProvider), isFalse);
    });

    test('a phone that cannot check keeps it off', () async {
      final auth = FakeAuthenticator(UnlockResult.unavailable);
      final c = open(auth, MemoryKeyStore());
      await expectLater(
        c.read(appLockSettingsProvider).setEnabled(true),
        throwsA(isA<AppLockNotEnabled>()),
      );
    });

    test('turning it off needs no check', () async {
      final auth = FakeAuthenticator();
      final c = open(auth, MemoryKeyStore());
      final lock = c.read(appLockSettingsProvider);
      await lock.setEnabled(true);
      auth.reasons.clear();
      await lock.setEnabled(false);
      expect(auth.reasons, isEmpty);
      expect(await lock.isEnabled(), isFalse);
    });
  });

  group('reauth service', () {
    Future<String> token(FakeSignIn s) async => _container(
      MemoryKeyStore(),
      overrides: [signInServiceProvider.overrideWithValue(s)],
    ).read(reauthServiceProvider).freshIdToken();

    test('Google signs in again for a fresh token', () async {
      final s = FakeSignIn()
        ..provider = SignInProvider.google
        ..result = const SignInResult.firebase('g-token');
      expect(await token(s), 'g-token');
      expect(s.calls, 1);
    });

    test('Apple signs in again for a fresh token', () async {
      final s = FakeSignIn()
        ..provider = SignInProvider.apple
        ..result = const SignInResult.firebase('a-token');
      expect(await token(s), 'a-token');
    });

    test('phone uses the recent sign-in', () async {
      final s = FakeSignIn()
        ..provider = SignInProvider.phone
        ..recentToken = 'p-token';
      expect(await token(s), 'p-token');
      expect(s.calls, 0);
    });

    test('phone with an old sign-in asks to verify with the phone', () async {
      final s = FakeSignIn()..provider = SignInProvider.phone;
      await expectLater(token(s), throwsA(isA<ReauthNeedsPhone>()));
    });

    test('Truecaller-only users are asked to verify with the phone', () async {
      await expectLater(token(FakeSignIn()), throwsA(isA<ReauthNeedsPhone>()));
    });

    test(
      'a cancelled Google sheet fails the delete, not a stale token',
      () async {
        final s = FakeSignIn()
          ..provider = SignInProvider.google
          ..fail['google'] = const SignInFailure(SignInFailureKind.cancelled);
        await expectLater(token(s), throwsA(isA<SignInFailure>()));
      },
    );
  });

  group('user name', () {
    ProviderContainer open({
      String? profileName,
      String? signedIn,
      MemoryKeyStore? keys,
    }) {
      final api = FakeApi()
        ..on(
          'GET',
          '/v1/me',
          (_) => FakeReply(200, userJson(name: profileName ?? '')),
        );
      final c = _container(
        keys ?? MemoryKeyStore(),
        overrides: [
          apiClientProvider.overrideWithValue(
            ApiHarness(api, session: oldSession).client,
          ),
          initialAuthStateProvider.overrideWithValue(const Ready()),
        ],
      );
      c.read(signedInNameProvider.notifier).set(signedIn);
      return c;
    }

    Future<String> name(ProviderContainer c) async {
      c.listen(userNameProvider, (_, _) {});
      await c.read(profileProvider.future);
      return c.read(userNameProvider);
    }

    test('the profile name wins', () async {
      expect(await name(open(profileName: 'Asha', signedIn: 'Other')), 'Asha');
    });

    test('a blank profile name falls back to the sign-in name', () async {
      expect(await name(open(profileName: '  ', signedIn: 'Rohan')), 'Rohan');
    });

    test('nothing known is empty', () async {
      expect(await name(open()), '');
    });

    test('before the profile loads, the sign-in name shows', () {
      final c = open(signedIn: 'Rohan');
      expect(c.read(userNameProvider), 'Rohan');
    });

    test('with no profile or sign-in name, the saved name is used', () async {
      final keys = MemoryKeyStore();
      await saveUserName(keys, 'Asha Rao');
      final c = open(keys: keys);
      c.listen(userNameProvider, (_, _) {});
      await c.read(savedUserNameProvider.future);
      expect(c.read(userNameProvider), 'Asha Rao');
    });

    test('a saved name that cannot be read counts as none', () async {
      final c = open(keys: _ThrowingKeys());
      expect(await c.read(savedUserNameProvider.future), '');
    });
  });
}

class _ThrowingKeys extends MemoryKeyStore {
  @override
  Future<List<int>?> read(String name) async =>
      name == savedUserNameKey ? throw StateError('locked') : super.read(name);
}
