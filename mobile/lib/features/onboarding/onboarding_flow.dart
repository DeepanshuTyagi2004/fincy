import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/import_controller.dart';
import '../../app/key_store.dart';
import '../../app/onboarding_flag.dart';
import '../../app/providers.dart';

/// Longest display name.
const nameMaxLength = 24;

/// The steps in the order a build before the banks step stored them: one
/// byte, the index. Kept so a user mid-onboarding resumes at the same step.
const _legacyOrder = [
  OnboardingStep.name,
  OnboardingStep.swipes,
  OnboardingStep.sms,
  OnboardingStep.shortcuts,
  OnboardingStep.notif,
  OnboardingStep.import,
];

/// A stored step: the step's name as UTF-8 (stable when steps are added),
/// or a legacy one-byte index. Null for anything else.
OnboardingStep? _decodeStep(List<int> raw) {
  if (raw.length == 1) {
    return raw[0] < _legacyOrder.length ? _legacyOrder[raw[0]] : null;
  }
  final name = utf8.decode(raw, allowMalformed: true);
  return OnboardingStep.values.where((s) => s.name == name).firstOrNull;
}

/// The step to resume at: the stored one, or the first. A read that fails
/// starts over at the first step, which is harmless.
Future<OnboardingStep> readOnboardingStep(KeyStore keys) async {
  try {
    final raw = await keys.read(onboardingStepKeyName);
    if (raw != null) return _decodeStep(raw) ?? OnboardingStep.name;
  } on Object {
    // Fall through to the first step.
  }
  return OnboardingStep.name;
}

Future<void> _writeStep(KeyStore keys, OnboardingStep step) async {
  try {
    await keys.write(onboardingStepKeyName, utf8.encode(step.name));
  } on Object {
    // Best effort: the next start resumes one step earlier.
  }
}

/// Moves the first run from step to step. Steps that do not apply are
/// skipped: the SMS, banks, notification-access and import steps are Android
/// only, import also needs the SMS permission, and Shortcuts is off for now.
class OnboardingFlow {
  OnboardingFlow(this._ref);

  final Ref _ref;

  bool _applies(OnboardingStep step) {
    final android = _ref.read(platformProvider) == TargetPlatform.android;
    return switch (step) {
      OnboardingStep.sms ||
      OnboardingStep.banks ||
      OnboardingStep.notifAccess => android,
      // Its buttons promise an App Intent for SMS that is not built yet
      // (#31, #34); the page and its route wait for it.
      OnboardingStep.shortcuts => false,
      OnboardingStep.import =>
        android && _ref.read(smsPermissionGrantedProvider) == true,
      _ => true,
    };
  }

  /// Where [step] stands among the steps this phone shows, and how many there
  /// are. The import is the result, not a step, so it is not counted.
  (int, int) numbered(OnboardingStep step) {
    final shown = [
      for (final s in OnboardingStep.values)
        if (s != OnboardingStep.import && _applies(s)) s,
    ];
    return (shown.indexOf(step) + 1, shown.length);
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
