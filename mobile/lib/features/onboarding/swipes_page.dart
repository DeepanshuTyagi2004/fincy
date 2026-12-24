import 'dart:async';

import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/dealt.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/asking_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/first_run_scaffold.dart';
import '../../widgets/swipe_deck.dart';
import '../../app/categories.dart';
import '../../app/format.dart';
import 'onboarding_flow.dart';
import 'step_top.dart';

/// Teaches the two swipes on a made-up payment, before the permissions.
/// Nothing is read or saved, and "Next" does not wait for a swipe.
class SwipesPage extends ConsumerStatefulWidget {
  const SwipesPage({super.key});

  @override
  ConsumerState<SwipesPage> createState() => _SwipesPageState();
}

class _SwipesPageState extends ConsumerState<SwipesPage> {
  final _deck = SwipeDeckController();
  SwipeDirection? _answer;

  @override
  void dispose() {
    _deck.dispose();
    super.dispose();
  }

  Future<void> _finish() =>
      ref.read(onboardingFlowProvider).advance(OnboardingStep.swipes);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final answer = _answer;
    void swipe(SwipeDirection dir) => unawaited(_deck.swipe(dir));
    final left = FincyButton(
      label: l10n.practiceLater,
      icon: Icons.chevron_left_rounded,
      kind: FincyButtonKind.secondary,
      onPressed: answer == null ? () => swipe(SwipeDirection.left) : null,
    );
    final right = FincyButton(
      label: l10n.practiceYes,
      icon: Icons.chevron_right_rounded,
      kind: FincyButtonKind.secondary,
      onPressed: answer == null ? () => swipe(SwipeDirection.right) : null,
    );
    return FirstRunScaffold(
      top: const StepTop(OnboardingStep.swipes),
      hero: FirstRunHero(
        title: l10n.practiceTitle,
        subtitle: l10n.practiceBody,
      ),
      body: [
        AskingStack<String>(
          items: const ['practice'],
          itemKey: (item) => item,
          controller: _deck,
          yesLabel: l10n.practiceYes,
          laterLabel: l10n.practiceLater,
          onSwiped: (_, dir) async => setState(() => _answer = dir),
          onEmpty: (context) => Center(
            child: Semantics(
              liveRegion: true,
              child: Text(
                answer == SwipeDirection.left
                    ? l10n.practiceDoneLater
                    : l10n.practiceDoneYes,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium!.copyWith(
                  color: context.fincyColors.text,
                ),
              ),
            ),
          ),
          cardBuilder: (context, _, _) => AskingCard(
            dealt: Dealt.derived('practice'),
            header: Text(l10n.practiceWho),
            title: l10n.practiceQuestion,
            figure: AskFigure(
              amount: formatRupees(const Paise(64000)),
              line: l10n.askQuestion(categoryLabel(l10n, 'groceries')),
            ),
            body: l10n.practiceWhy,
          ),
        ),
        const SizedBox(height: Space.s16),
        if (stackButtons(context)) ...[
          right,
          const SizedBox(height: Space.s8),
          left,
        ] else
          Row(
            children: [
              Expanded(child: left),
              const SizedBox(width: Space.s8),
              Expanded(child: right),
            ],
          ),
      ],
      actions: [
        FincyButton(
          label: l10n.swipesNext,
          onPressed: () => unawaited(_finish()),
        ),
      ],
    );
  }
}
