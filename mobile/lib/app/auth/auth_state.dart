import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/splits/pending_people.dart';
import '../providers.dart';
import '../routes.dart';

/// The onboarding screens after sign-in, in order.
enum OnboardingStep {
  name(Routes.name),
  swipes(Routes.swipes),
  sms(Routes.sms),
  shortcuts(Routes.shortcuts),
  notif(Routes.notif),
  import(Routes.import);

  const OnboardingStep(this.path);
  final String path;
}

/// Where the user stands: no session, signing up, behind the app lock, or in.
sealed class AuthState {
  const AuthState();
}

class SignedOut extends AuthState {
  const SignedOut();
}

class Onboarding extends AuthState {
  const Onboarding(this.step);
  final OnboardingStep step;
}

class Locked extends AuthState {
  const Locked();
}

class Ready extends AuthState {
  const Ready();
}

/// Where a run starts. Overridden at start from the stored session.
final initialAuthStateProvider = Provider<AuthState>(
  (ref) => const SignedOut(),
);

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => ref.watch(initialAuthStateProvider);

  /// Signing out (and so deleting the account) also erases the people not on
  /// Fincy that this device keeps for splits.
  void signOut() {
    state = const SignedOut();
    try {
      unawaited(wipePendingPeople(ref.read(keyStoreProvider)));
    } on Object {
      // No key store in this scope (a test); nothing to wipe.
    }
  }

  void startOnboarding(OnboardingStep step) => state = Onboarding(step);
  void lock() => state = const Locked();
  void ready() => state = const Ready();
}

final authStateProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
