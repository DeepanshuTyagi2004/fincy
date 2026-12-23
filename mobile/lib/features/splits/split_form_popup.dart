import 'package:flutter/material.dart';

import '../../app/theme/splits_tokens.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_card.dart';
import 'group_avatar.dart' show CoverFaces;

/// The popup sheet's top: "Split ₹1,200 · Diya Gupta", the payment's source
/// line, an edit button for the amount and a close button. While [editing] the
/// amount field from the form sits under the title.
class SplitPopupHeader extends StatelessWidget {
  const SplitPopupHeader({
    super.key,
    required this.title,
    required this.sourceLine,
    required this.editing,
    this.canEditAmount = true,
    required this.amountField,
    required this.onEdit,
    required this.onClose,
    this.cover,
    this.amount = '',
  });

  /// The payment popup's Who step: the head is a card in this silk, asking
  /// "Who is in?" under [amount]; [title] is not shown.
  final Pigment? cover;
  final String amount;

  final String title;
  final String? sourceLine;
  final bool editing;

  /// Whether the edit button shows (not while the field is out of the header).
  final bool canEditAmount;
  final Widget amountField;
  final VoidCallback onEdit;
  final VoidCallback onClose;

  Widget _asking(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(amount, style: FincyType.n60),
            ),
          ),
          FincyIconButton(
            key: const ValueKey('split-close'),
            icon: Icons.close_rounded,
            label: l10n.splitsClose,
            onPressed: onClose,
          ),
        ],
      ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.splitWhoIsIn, style: FincyType.say26),
          ),
          if (!editing && canEditAmount)
            OutlinedButton.icon(
              key: const ValueKey('split-edit-amount'),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.splitChangeAmount),
              onPressed: onEdit,
              style: OutlinedButton.styleFrom(
                foregroundColor: Pigments.onBright,
                side: const BorderSide(color: Pigments.onBright),
              ),
            ),
        ],
      ),
      if (sourceLine != null) Text(sourceLine!, style: FincyType.s),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    if (cover case final pigment?) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CoverCard(pigment: pigment, child: _asking(l10n)),
          if (editing) ...[const SizedBox(height: Space.s12), amountField],
        ],
      );
    }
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
            if (!editing && canEditAmount)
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
  const SplitHowRow({
    super.key,
    required this.summary,
    required this.onTap,
    this.names = const [],
    this.amount,
  });

  final String summary;
  final VoidCallback onTap;

  /// Who is in, for their faces.
  final List<String> names;
  final String? amount;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final soft = context.fincyColors.soft;
    return FincyCard(
      padding: FincyCard.inset,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Row(
            children: [
              if (names.isNotEmpty) ...[
                CoverFaces(names: names),
                const SizedBox(width: Space.s12),
              ],
              Expanded(
                child: amount == null
                    ? Text(summary, style: text.bodyLarge)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(amount!, style: text.titleMedium),
                          Text(
                            summary,
                            style: text.bodySmall!.copyWith(color: soft),
                          ),
                        ],
                      ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// The popup's pinned bottom: what the split comes to ([line]), or the problem
/// ([error], in the line's place) and "Save split". At big text the line and the
/// button stack.
class SplitPinnedBar extends StatelessWidget {
  const SplitPinnedBar({
    super.key,
    required this.line,
    required this.lineIsError,
    required this.error,
    required this.label,
    required this.onSave,
    this.errorActionLabel,
    this.onErrorAction,
  });

  final String? line;
  final bool lineIsError;
  final String? error;

  final String label;
  final VoidCallback? onSave;

  /// An action beside the [error] ("Invite" when someone must join Fincy).
  final String? errorActionLabel;
  final VoidCallback? onErrorAction;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    // An error takes the line's place, so the footer never grows.
    final message = error ?? line;
    final action = errorActionLabel;
    final messageText = message == null
        ? const SizedBox.shrink()
        : Semantics(
            liveRegion: error != null,
            child: Text(
              message,
              // Two lines at most, so the footer never outgrows the sheet.
              // An error with an action is read in full, never cut.
              maxLines: action != null && error != null
                  ? null
                  : SplitsTokens.pinnedMessageLines,
              overflow: action != null && error != null
                  ? null
                  : TextOverflow.ellipsis,
              style: text.bodyLarge!.copyWith(
                color: error != null || lineIsError
                    ? colors.error
                    : colors.text,
              ),
            ),
          );
    final lineText = error != null && action != null
        ? Row(
            children: [
              Flexible(child: messageText),
              TextButton(onPressed: onErrorAction, child: Text(action)),
            ],
          )
        : messageText;
    final save = FincyButton(
      kind: FincyButtonKind.outline,
      label: label,
      expand: false,
      onPressed: onSave,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (stackButtons(context) || (error != null && action != null)) ...[
          lineText,
          const SizedBox(height: Space.s8),
          FincyButton(
            kind: FincyButtonKind.outline,
            label: label,
            onPressed: onSave,
          ),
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

/// A chip-sized blank while the server's people load, so the form is drawn
/// at once and nothing jumps when they arrive.
class SplitChipPlaceholder extends StatelessWidget {
  const SplitChipPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: FincyCard(
      key: Key('split-chip-placeholder'),
      radius: Radii.pill,
      child: SizedBox(
        width: SplitsTokens.placeholderChipWidth,
        height: SplitsTokens.placeholderChipHeight,
      ),
    ),
  );
}
