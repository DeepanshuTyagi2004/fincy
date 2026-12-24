import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/step_numeral.dart';
import 'onboarding_flow.dart';

/// The "3 of 7" at the top of a sign-up step.
class StepTop extends ConsumerWidget {
  const StepTop(this.step, {super.key});

  final OnboardingStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (at, of) = ref.read(onboardingFlowProvider).numbered(step);
    return Padding(
      padding: const EdgeInsets.only(
        left: Space.screen,
        top: Space.s16,
        right: Space.screen,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: StepNumeral(step: at, total: of),
      ),
    );
  }
}
