import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/key_store.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';

/// Longest display name.
const nameMaxLength = 24;

const _stepKeyName = 'onboarding_step';

/// The step to resume at: the stored one, or the first. A read that fails
/// starts over at the first step, which is harmless.
Future<OnboardingStep> readOnboardingStep(KeyStore keys) async {
  try {
    final raw = await keys.read(_stepKeyName);
    if (raw != null &&
        raw.length == 1 &&
        raw[0] < OnboardingStep.values.length) {
      return OnboardingStep.values[raw[0]];
    }
  } on Object {
    // Fall through to the first step.
  }
  return OnboardingStep.name;
}

Future<void> _writeStep(KeyStore keys, OnboardingStep step) async {
  try {
    await keys.write(_stepKeyName, [step.index]);
  } on Object {
    // Best effort: the next start resumes one step earlier.
  }
}

/// Moves the first run from step to step. Steps that do not apply are
/// skipped: the SMS and import steps are Android only, Shortcuts is iPhone
/// only, and import also needs the SMS permission.
class OnboardingFlow {
  OnboardingFlow(this._ref);

  final Ref _ref;

  bool _applies(OnboardingStep step) {
    final android = _ref.read(platformProvider) == TargetPlatform.android;
    return switch (step) {
      OnboardingStep.sms => android,
      OnboardingStep.shortcuts => !android,
      OnboardingStep.import =>
        android && _ref.read(smsPermissionGrantedProvider) == true,
      _ => true,
    };
  }

  /// Goes to the step after [from], or ends the first run.
  Future<void> advance(OnboardingStep from) async {
    final keys = _ref.read(keyStoreProvider);
    final auth = _ref.read(authStateProvider.notifier);
    for (final step in OnboardingStep.values.skip(from.index + 1)) {
      if (!_applies(step)) continue;
      await _writeStep(keys, step);
      auth.startOnboarding(step);
      return;
    }
    await markOnboarded(keys);
    auth.ready();
  }
}

final onboardingFlowProvider = Provider<OnboardingFlow>(OnboardingFlow.new);
