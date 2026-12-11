import 'package:fincy/app/api/api_exception.dart';
import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/api/session_store.dart';
import 'package:fincy/app/auth/auth_redirect.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/auth/entitlement.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/app/router.dart';
import 'package:fincy/app/routes.dart';
import 'package:fincy/features/splits/pending_people.dart';
import 'package:fincy/features/splits/split_snapshot.dart';
import 'package:fincy/features/splits/splits_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fake_api.dart';
import '../../support/memory_key_store.dart';

void main() {
  group('authRedirect', () {
    test('signed out goes to sign-in', () {
      expect(authRedirect(const SignedOut(), Routes.home), Routes.signIn);
      expect(authRedirect(const SignedOut(), Routes.signIn), isNull);
      expect(authRedirect(const SignedOut(), Routes.otp), isNull);
    });

    test('ready goes to home from the auth screens', () {
      expect(authRedirect(const Ready(), Routes.signIn), Routes.home);
      expect(authRedirect(const Ready(), Routes.otp), Routes.home);
      expect(authRedirect(const Ready(), Routes.lock), Routes.home);
      expect(authRedirect(const Ready(), Routes.name), Routes.home);
      expect(authRedirect(const Ready(), Routes.onboarding), Routes.home);
      expect(authRedirect(const Ready(), Routes.onboardingSms), isNull);
      expect(authRedirect(const Ready(), Routes.onboardingImport), isNull);
      expect(authRedirect(const Ready(), Routes.profile), isNull);
      expect(authRedirect(const Ready(), Routes.home), isNull);
    });

    test('onboarding keeps to its screens and resumes at its step', () {
      const auth = Onboarding(OnboardingStep.sms);
      expect(authRedirect(auth, Routes.home), Routes.sms);
      expect(authRedirect(auth, Routes.signIn), Routes.sms);
      expect(authRedirect(auth, Routes.sms), isNull);
      expect(authRedirect(auth, Routes.notif), Routes.sms);
      expect(authRedirect(auth, Routes.onboardingSms), isNull);
    });

    test('locked shows only the lock', () {
      expect(authRedirect(const Locked(), Routes.home), Routes.lock);
      expect(authRedirect(const Locked(), Routes.lock), isNull);
    });
  });

  group('AuthNotifier', () {
    test('starts from the initial state and follows its methods', () {
      final c = ProviderContainer(
        overrides: [initialAuthStateProvider.overrideWithValue(const Ready())],
      );
      addTearDown(c.dispose);
      expect(c.read(authStateProvider), isA<Ready>());
      final n = c.read(authStateProvider.notifier);
      n.signOut();
      expect(c.read(authStateProvider), isA<SignedOut>());
      n.startOnboarding(OnboardingStep.name);
      expect(
        (c.read(authStateProvider) as Onboarding).step,
        OnboardingStep.name,
      );
      n.lock();
      expect(c.read(authStateProvider), isA<Locked>());
      n.ready();
      expect(c.read(authStateProvider), isA<Ready>());
    });

    test('signing out wipes the pending people kept on the device', () async {
      final keys = MemoryKeyStore();
      await PendingStore(keys, 'u1').write(
        const PendingState(
          members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
        ),
      );
      await SplitSnapshotStore(keys, 'u1').write(
        const SplitSnapshot(
          meId: 'u1',
          groups: [],
          people: [],
          groupMembers: {},
        ),
      );
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          initialAuthStateProvider.overrideWithValue(const Ready()),
        ],
      );
      addTearDown(c.dispose);
      c.read(authStateProvider.notifier).signOut(wipeLocal: true);
      await pumpEventQueue();
      expect((await PendingStore(keys, 'u1').read()).members, isEmpty);
      expect(await SplitSnapshotStore(keys, 'u1').read(), isNull);
    });

    test('a forced sign-out keeps the pending people', () async {
      final keys = MemoryKeyStore();
      await PendingStore(keys, 'u1').write(
        const PendingState(
          members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
        ),
      );
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          initialAuthStateProvider.overrideWithValue(const Ready()),
        ],
      );
      addTearDown(c.dispose);
      c.read(authStateProvider.notifier).signOut();
      await pumpEventQueue();
      expect((await PendingStore(keys, 'u1').read()).members, hasLength(1));
    });

    test('the API client\'s forced sign-out does not wipe', () async {
      final keys = MemoryKeyStore();
      await PendingStore(keys, 'u1').write(
        const PendingState(
          members: [PendingMember(id: 'p-1', name: 'Kabir', phone: '1')],
        ),
      );
      final api = FakeApi()
        ..on(
          'POST',
          '/v1/auth/refresh',
          (_) => const FakeReply(401, {'error': 'refresh_reused'}),
        )
        ..on('GET', '/v1/me', (_) => const FakeReply(401, {}));
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          initialAuthStateProvider.overrideWithValue(const Ready()),
          httpClientProvider.overrideWithValue(api.client),
        ],
      );
      addTearDown(c.dispose);
      await c.read(sessionStoreProvider).write(oldSession);
      await expectLater(
        c.read(apiClientProvider).get('/v1/me'),
        throwsA(isA<ApiException>()),
      );
      expect(c.read(authStateProvider), isA<SignedOut>());
      await pumpEventQueue();
      expect((await PendingStore(keys, 'u1').read()).members, hasLength(1));
    });

    test('the splits repository survives lock and unlock, not sign-out', () {
      final c = ProviderContainer(
        overrides: [
          initialAuthStateProvider.overrideWithValue(const Ready()),
          apiClientProvider.overrideWithValue(
            ApiHarness(FakeApi(), session: oldSession).client,
          ),
        ],
      );
      addTearDown(c.dispose);
      final repo = c.read(splitsRepositoryProvider);
      final auth = c.read(authStateProvider.notifier);
      auth
        ..lock()
        ..ready();
      expect(identical(c.read(splitsRepositoryProvider), repo), isTrue);
      auth.signOut();
      expect(identical(c.read(splitsRepositoryProvider), repo), isFalse);
    });

    test('default is signed out; every step has its path', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(authStateProvider), isA<SignedOut>());
      expect(OnboardingStep.import.path, Routes.import);
    });
  });

  test('entitlement is Free until the premium task', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(entitlementProvider).premium, isFalse);
  });

  test(
    'apiClientProvider signs the user out when a refresh is refused',
    () async {
      final api = FakeApi();
      api.on('GET', '/v1/me', (_) => const FakeReply(401));
      api.on('POST', '/v1/auth/refresh', (_) => const FakeReply(401));
      final keys = MemoryKeyStore();
      await SessionStore(keys).write(oldSession);
      final c = ProviderContainer(
        overrides: [
          keyStoreProvider.overrideWithValue(keys),
          httpClientProvider.overrideWithValue(api.client),
          initialAuthStateProvider.overrideWithValue(const Ready()),
        ],
      );
      addTearDown(c.dispose);
      await expectLater(
        c.read(apiClientProvider).get('/v1/me'),
        throwsA(isA<ApiException>()),
      );
      expect(c.read(authStateProvider), isA<SignedOut>());
    },
  );

  test('the default http client is made and closed with the container', () {
    final c = ProviderContainer();
    expect(c.read(httpClientProvider), isNotNull);
    c.dispose();
  });

  test('routes: constants build parameterised paths', () {
    expect(Routes.txn(3), '/txn/3');
    expect(Routes.settingsOf('privacy'), '/settings/privacy');
    expect(Routes.groupOf('g'), '/group/g');
    expect(Routes.personOf('p'), '/person/p');
    expect(Routes.settleOf('s'), '/settle/s');
    expect(createRouter, isNotNull);
  });
}
