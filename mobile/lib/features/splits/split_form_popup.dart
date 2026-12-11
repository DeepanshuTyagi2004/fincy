import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_card.dart';

/// The popup sheet's top: "Split ₹1,200 · Diya Gupta", the payment's source
/// line, an edit button for the amount and a close button. While [editing] the
/// amount field from the form sits under the title.
class SplitPopupHeader extends StatelessWidget {
  const SplitPopupHeader({
    super.key,
    required this.title,
    required this.sourceLine,
    required this.editing,
    required this.amountField,
    required this.onEdit,
    required this.onClose,
  });

  final String title;
  final String? sourceLine;
  final bool editing;
  final Widget amountField;
  final VoidCallback onEdit;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: text.titleLarge),
                  ),
                  if (sourceLine != null)
                    Text(
                      sourceLine!,
                      style: text.bodySmall!.copyWith(color: colors.text2),
                    ),
                ],
              ),
            ),
            if (!editing)
              IconButton(
                key: const ValueKey('split-edit-amount'),
                tooltip: l10n.splitEditAmount,
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
            IconButton(
              key: const ValueKey('split-close'),
              tooltip: l10n.splitsClose,
              icon: const Icon(Icons.close_rounded),
              onPressed: onClose,
            ),
          ],
        ),
        if (editing) ...[const SizedBox(height: Space.s12), amountField],
      ],
    );
  }
}

/// The one tappable line that says who paid and how it is split; opens the
/// How to split step.
class SplitHowRow extends StatelessWidget {
  const SplitHowRow({super.key, required this.summary, required this.onTap});

  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FincyCard(
      padding: FincyCard.inset,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Row(
            children: [
              Expanded(child: Text(summary, style: text.bodyLarge)),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// The popup's pinned bottom: what the split comes to ([line]), the problem if
/// there is one ([error]) and "Save split". At big text the line and the
/// button stack.
class SplitPinnedBar extends StatelessWidget {
  const SplitPinnedBar({
    super.key,
    required this.line,
    required this.lineIsError,
    required this.error,
    required this.extra,
    required this.label,
    required this.onSave,
  });

  final String? line;
  final bool lineIsError;
  final String? error;

  /// Anything else the form wants above the button (the not-connected notice).
  final Widget? extra;
  final String label;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final lineText = line == null
        ? const SizedBox.shrink()
        : Text(
            line!,
            style: text.bodyLarge!.copyWith(
              color: lineIsError ? colors.error : colors.text,
            ),
          );
    final save = FincyButton(label: label, expand: false, onPressed: onSave);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              error!,
              style: text.bodyMedium!.copyWith(color: colors.error),
            ),
          ),
          const SizedBox(height: Space.s8),
        ],
        if (extra != null) ...[extra!, const SizedBox(height: Space.s8)],
        if (stackButtons(context)) ...[
          lineText,
          const SizedBox(height: Space.s8),
          FincyButton(label: label, onPressed: onSave),
        ] else
          Row(
            children: [
              Expanded(child: lineText),
              const SizedBox(width: Space.s12),
              save,
            ],
          ),
      ],
    );
  }
}
