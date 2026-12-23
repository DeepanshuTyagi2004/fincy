import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../widgets/dot_digits.dart';
import '../../widgets/states.dart';
import '../../app/theme/splits_tokens.dart';
import 'splits_widgets.dart' show TicketCountdown;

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
    this.canEditAmount = true,
    required this.amountField,
    required this.onEdit,
    required this.onClose,
  });

  final String title;
  final String? sourceLine;
  final bool editing;

  /// Whether the edit button shows (not while the field is out of the header).
  final bool canEditAmount;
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

/// The free-plan wait inside the popup, the same 10 seconds as the countdown
/// page: hands back the ticket once counted, or null when the user gives up.
class SplitPopupWait extends StatelessWidget {
  const SplitPopupWait({
    super.key,
    required this.onResult,
    required this.onOpenApp,
  });

  final ValueChanged<String?> onResult;
  final ValueChanged<String>? onOpenApp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final onOpenApp = this.onOpenApp;
    return TicketCountdown(
      builder:
          (
            context, {
            required ticket,
            required remaining,
            required failed,
            required reload,
          }) {
            if (failed) {
              return ErrorState(
                title: l10n.splitsWaitErrorTitle,
                message: l10n.splitsErrorMessage,
                actionLabel: l10n.splitsErrorRetry,
                onAction: reload,
                secondaryLabel: l10n.splitsNotNow,
                onSecondary: () => onResult(null),
              );
            }
            if (ticket == null) {
              return LoadingState(message: l10n.splitsWaitLoading);
            }
            return _Scrolling(
              children: [
                Semantics(
                  liveRegion: true,
                  label: l10n.splitsWaitSemantics(remaining),
                  child: ExcludeSemantics(
                    child: Column(
                      children: [
                        DotDigits('$remaining'),
                        const SizedBox(height: Space.s8),
                        Text(
                          l10n.splitsWaitSecondsToGo(remaining),
                          style: text.bodyMedium!.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Space.s24),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.splitsWaitTitle,
                    textAlign: TextAlign.center,
                    style: text.titleLarge,
                  ),
                ),
                const SizedBox(height: Space.s8),
                Text(
                  l10n.splitsWaitBody,
                  textAlign: TextAlign.center,
                  style: text.bodyLarge!.copyWith(color: colors.text2),
                ),
                const SizedBox(height: Space.s24),
                if (onOpenApp != null) ...[
                  FincyButton(
                    kind: FincyButtonKind.outline,
                    label: l10n.splitsGoUnlimited,
                    onPressed: () => onOpenApp(Routes.paywall),
                  ),
                  const SizedBox(height: Space.s12),
                ],
                FincyButton(
                  label: l10n.splitsSave,
                  kind: FincyButtonKind.secondary,
                  onPressed: remaining > 0 ? null : () => onResult(ticket),
                ),
                const SizedBox(height: Space.s12),
                FincyButton(
                  label: l10n.splitsNotNow,
                  kind: FincyButtonKind.secondary,
                  onPressed: () => onResult(null),
                ),
              ],
            );
          },
    );
  }
}

/// Popup content: a plain column, the sheet around it scrolls.
class _Scrolling extends StatelessWidget {
  const _Scrolling({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  );
}

/// The block inside the popup: the free daily splits are used up (402).
class SplitPopupLimit extends StatelessWidget {
  const SplitPopupLimit({
    super.key,
    required this.onOpenApp,
    required this.onNotNow,
  });

  final ValueChanged<String>? onOpenApp;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    final onOpenApp = this.onOpenApp;
    return _Scrolling(
      children: [
        Semantics(
          header: true,
          child: Text(
            l10n.splitsLimitTitle,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
        ),
        const SizedBox(height: Space.s8),
        Text(
          l10n.splitsLimitBody,
          textAlign: TextAlign.center,
          style: text.bodyLarge!.copyWith(color: colors.text2),
        ),
        const SizedBox(height: Space.s24),
        if (onOpenApp != null) ...[
          FincyButton(
            kind: FincyButtonKind.outline,
            label: l10n.splitsGoUnlimited,
            onPressed: () => onOpenApp(Routes.paywall),
          ),
          const SizedBox(height: Space.s12),
        ],
        FincyButton(
          label: l10n.splitsNotNow,
          kind: FincyButtonKind.secondary,
          onPressed: onNotNow,
        ),
      ],
    );
  }
}
