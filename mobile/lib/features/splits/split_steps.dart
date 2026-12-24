import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/screen_header.dart';

/// The steps of the split drawer. A split started without a payment begins
/// with [payment]; the others are Who, How and Details, in that order.
enum SplitStep { payment, who, how, details }

/// Height of the progress line's segments.
const double _progressHeight = 3;

/// The drawer's step header: a back button (from the second step on), the
/// step names and a progress line under them. A name is tappable when
/// [canGo] says its step can be entered; the current one never is.
class SplitStepHeader extends StatelessWidget {
  const SplitStepHeader({
    super.key,
    required this.step,
    required this.steps,
    required this.canGo,
    required this.onStep,
  });

  final SplitStep step;

  /// The steps this drawer has, in order.
  final List<SplitStep> steps;

  /// Whether the user may jump to a step from here.
  final bool Function(SplitStep) canGo;
  final ValueChanged<SplitStep> onStep;

  String _label(AppLocalizations l10n, SplitStep s) => switch (s) {
    SplitStep.payment => l10n.splitStepPayment,
    SplitStep.who => l10n.splitStepWho,
    SplitStep.how => l10n.splitStepHow,
    SplitStep.details => l10n.splitStepDetails,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final at = steps.indexOf(step);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (at > 0)
              IconButton(
                key: const ValueKey('split-step-back'),
                tooltip: l10n.splitStepBack,
                icon: backChevron,
                onPressed: () => onStep(steps[at - 1]),
              ),
            for (final s in steps)
              Expanded(
                child: Semantics(
                  selected: s == step,
                  button: s != step && canGo(s),
                  child: InkWell(
                    key: ValueKey('split-step-${s.name}'),
                    onTap: s != step && canGo(s) ? () => onStep(s) : null,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: Space.minTarget,
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${steps.indexOf(s) + 1}  ${_label(l10n, s)}',
                            maxLines: 1,
                            style: text.labelLarge!.copyWith(
                              color: s == step ? colors.text : colors.soft,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            for (final s in steps)
              Expanded(
                child: Container(
                  height: _progressHeight,
                  margin: const EdgeInsets.symmetric(horizontal: Space.s4),
                  decoration: BoxDecoration(
                    color: steps.indexOf(s) <= at ? colors.text : colors.line,
                    borderRadius: BorderRadius.circular(_progressHeight),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
