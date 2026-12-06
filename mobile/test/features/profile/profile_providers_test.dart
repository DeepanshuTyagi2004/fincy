import 'package:fincy/app/key_store.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/profile/profile_providers.dart';
import 'package:fincy/app/theme/orb_tokens.dart';
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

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

    test('Auto asks the hook with the current time', () async {
      DateTime? seen;
      final c = _container(
        MemoryKeyStore(),
        overrides: [
          autoThemeModeProvider.overrideWithValue((now) {
            seen = now;
            return ThemeMode.dark;
          }),
        ],
      );
      await c.read(themeChoiceProvider.notifier).set(ThemeChoice.auto);
      expect(c.read(themeModeProvider), ThemeMode.dark);
      expect(seen, DateTime.utc(2026, 12, 9, 6));
    });

    test('without the clock task, Auto follows the system', () async {
      final c = _container(MemoryKeyStore());
      await c.read(themeChoiceProvider.notifier).set(ThemeChoice.auto);
      expect(c.read(themeModeProvider), ThemeMode.system);
    });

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

  test('the defaults: no app lock, no reauth service', () async {
    final c = _container(MemoryKeyStore());
    final lock = c.read(appLockSettingsProvider);
    expect(lock.available, isFalse);
    expect(await lock.isEnabled(), isFalse);
    await lock.setEnabled(true);
    expect(await lock.isEnabled(), isFalse);
    expect(() => c.read(reauthServiceProvider), throwsA(anything));
  });
}
