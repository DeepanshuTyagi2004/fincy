import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/poster_text.dart';

/// One open question in a list: what it is about, the amount, what Fincy asks
/// and why, then its answers.
class AskRow extends StatelessWidget {
  const AskRow({
    super.key,
    required this.who,
    required this.when,
    required this.question,
    required this.why,
    required this.actions,
    this.leading,
    this.amount,
    this.onOpen,
  });

  final Widget? leading;
  final String who;
  final String when;
  final String? amount;
  final String question;
  final String why;

  /// The answers, the first one the yes.
  final List<AskAction> actions;

  /// Opens what the question is about.
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final soft = FincyType.s.copyWith(color: colors.soft);
    // Large text: the amount goes under the payee, so neither is squeezed.
    final large =
        MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;
    final sum = amount == null
        ? null
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              amount!,
              maxLines: 1,
              style: FincyType.n24.copyWith(color: colors.text),
            ),
          );
    final head = Row(
      children: [
        if (leading case final leading?) ...[
          leading,
          const SizedBox(width: Space.s12),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                who,
                maxLines: Sizes.payeeMaxLines,
                overflow: TextOverflow.ellipsis,
                style: FincyType.body.copyWith(color: colors.text),
              ),
              Text(when, style: soft),
              if (large) ?sum,
            ],
          ),
        ),
        if (!large && sum != null) ...[const SizedBox(width: Space.s12), sum],
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            onOpen == null
                ? head
                : Semantics(
                    button: true,
                    child: InkWell(
                      onTap: onOpen,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: Space.minTarget,
                        ),
                        child: head,
                      ),
                    ),
                  ),
            const SizedBox(height: Space.s12),
            PosterText(
              question,
              style: FincyType.say26.copyWith(color: colors.text),
            ),
            if (why.isNotEmpty) Text(why, style: soft),
            const SizedBox(height: Space.s12),
            Wrap(
              spacing: Space.s8,
              runSpacing: Space.s8,
              children: [
                for (final (i, action) in actions.indexed)
                  FincyButton(
                    key: action.key,
                    label: action.label,
                    expand: false,
                    kind: i == 0
                        ? FincyButtonKind.primary
                        : FincyButtonKind.secondary,
                    onPressed: action.onPressed,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

typedef AskAction = ({Key key, String label, VoidCallback onPressed});

/// "Later", on every list question.
AskAction laterAction(
  AppLocalizations l10n,
  String id,
  VoidCallback onPressed,
) => (
  key: ValueKey('later-$id'),
  label: l10n.justPaidLater,
  onPressed: onPressed,
);
