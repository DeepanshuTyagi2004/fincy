import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../routes.dart';
import 'auth_state.dart';

const _signInPaths = {Routes.signIn, Routes.otp};

const _legacyOnboardingPaths = {
  Routes.onboarding,
  Routes.onboardingSms,
  Routes.onboardingImport,
};

final _onboardingPaths = {
  for (final s in OnboardingStep.values) s.path,
  ..._legacyOnboardingPaths,
};

const _readyKeeps = {Routes.onboardingSms, Routes.onboardingImport};

/// The router's redirect rule: signed out sees only sign-in, a user in
/// onboarding sees only the screen of the current step (moving to a new step
/// moves the screen), a locked app shows only the lock and the scanner, a ready user
/// never sees any of those. Null means stay.
String? authRedirect(AuthState auth, String location) => switch (auth) {
  // The terms are linked from sign-in, so they open signed out too.
  SignedOut() =>
    _signInPaths.contains(location) ||
            location == Routes.terms ||
            location == Routes.accountDeleted
        ? null
        : Routes.signIn,
  Onboarding(:final step) =>
    location == step.path || _legacyOnboardingPaths.contains(location)
        ? null
        : step.path,
  // The scanner shows no financial data, so it opens behind the lock; it
  // reaches nothing else (closing it while locked goes straight to the lock).
  Locked() =>
    location == Routes.lock || location == Routes.scan ? null : Routes.lock,
  Ready() =>
    // Home's "Allow SMS access" opens the disclosure and import later.
    _readyKeeps.contains(location)
        ? null
        : _signInPaths.contains(location) ||
              _onboardingPaths.contains(location) ||
              location == Routes.lock
        ? Routes.home
        : null,
};

/// Lets the router re-run its redirect when the auth state changes.
class AuthRouting extends ChangeNotifier {
  AuthRouting(this._container) {
    _sub = _container.listen(authStateProvider, (_, _) => notifyListeners());
  }

  final ProviderContainer _container;
  late final ProviderSubscription<AuthState> _sub;

  AuthState get current => _container.read(authStateProvider);

  @override
  void dispose() {
    _sub.close();
    super.dispose();
  }
}
