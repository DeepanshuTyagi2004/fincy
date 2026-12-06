import 'package:fincy/app/api/api_providers.dart';
import 'package:fincy/app/auth/auth_state.dart';
import 'package:fincy/app/providers.dart';
import 'package:fincy/features/auth/sign_in_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/flow_harness.dart' show FakeSignIn;
import '../../support/memory_key_store.dart';

void main() {
  _baseUrlTests();
  test('a forced sign-out ends the Firebase and Google identity too', () async {
    final signIn = FakeSignIn();
    final c = ProviderContainer(
      overrides: [
        keyStoreProvider.overrideWithValue(MemoryKeyStore()),
        signInServiceProvider.overrideWithValue(signIn),
        initialAuthStateProvider.overrideWithValue(const Ready()),
      ],
    );
    addTearDown(c.dispose);
    // No session stored: a refresh finds none and signs the user out.
    await c.read(apiClientProvider).signOut();
    expect(c.read(authStateProvider), isA<SignedOut>());
    expect(signIn.signOuts, 1);
  });
}

void _baseUrlTests() {
  test('a release build refuses a non-https address', () {
    expect(
      () => checkedBaseUrl('http://localhost:8080', release: true),
      throwsStateError,
    );
    expect(
      checkedBaseUrl('https://api.fincy.app', release: true).host,
      'api.fincy.app',
    );
    expect(checkedBaseUrl('http://localhost:8080', release: false).port, 8080);
  });
}
