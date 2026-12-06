import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../routes.dart';
import 'auth_state.dart';

const _signInPaths = {Routes.signIn, Routes.otp};

final _onboardingPaths = {
  for (final s in OnboardingStep.values) s.path,
  Routes.onboarding,
  Routes.onboardingSms,
  Routes.onboardingImport,
};

/// The router's redirect rule: signed out sees only sign-in, a user in
/// onboarding sees only the onboarding screens (and goes to the current step
/// otherwise), a locked app shows only the lock, a ready user never sees any
/// of those. Null means stay.
String? authRedirect(AuthState auth, String location) => switch (auth) {
  SignedOut() => _signInPaths.contains(location) ? null : Routes.signIn,
  Onboarding(:final step) =>
    _onboardingPaths.contains(location) ? null : step.path,
  Locked() => location == Routes.lock ? null : Routes.lock,
  Ready() =>
    _signInPaths.contains(location) ||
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
