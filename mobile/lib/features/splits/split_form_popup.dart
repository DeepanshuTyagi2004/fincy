import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/theme/splits_tokens.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_type.dart';
import '../../app/theme/pigments.dart';
import '../../app/theme/frame_tokens.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/cover_card.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_icon_button.dart';
import '../../widgets/fincy_card.dart';
import '../../widgets/reveal.dart';
import '../../widgets/screen_header.dart';
import 'group_avatar.dart' show CoverFaces;
import '../linked/open_payment_body.dart';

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
    this.payee,
    this.cover,
    this.amount = '',
    this.onOpenPayment,
    this.onBack,
  });

  /// Back to the step before; null on the first one.
  final VoidCallback? onBack;

  /// Opens the payment being split; null when there is none.
  final VoidCallback? onOpenPayment;

  /// The payment popup's Who step: the head is a card in this silk, asking
  /// "Who is in?" under [amount]; [title] is not shown.
  final String? payee;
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

  /// [lines] about the payment, which open it.
  Widget _payment(List<Widget> lines) => switch (onOpenPayment) {
    final open? when lines.isNotEmpty => PaymentTap(
      key: const ValueKey('split-open-payment'),
      label: payee ?? title,
      onTap: open,
      children: lines,
    ),
    _ => Column(crossAxisAlignment: CrossAxisAlignment.start, children: lines),
  };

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
        spacing: Space.s12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(l10n.splitWhoIsIn, style: FincyType.say26),
          ),
          if (!editing && canEditAmount)
            // Built below the card, so it takes the card's own ink.
            Builder(
              builder: (context) {
                final ink = context.fincyColors.text;
                return OutlinedButton.icon(
                  key: const ValueKey('split-edit-amount'),
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(l10n.splitChangeAmount),
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: BorderSide(color: ink),
                  ),
                );
              },
            ),
        ],
      ),
      // Who was paid, then how and when.
      _payment([
        if (payee case final name? when name.isNotEmpty)
          Text(name, style: FincyType.body),
        if (sourceLine != null) Text(sourceLine!, style: FincyType.s),
      ]),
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
          _SilkHead(pigment: pigment, child: _asking(l10n)),
          if (editing) ...[const SizedBox(height: Space.s12), amountField],
        ],
      );
    }
    // At large text the words take their own line under the icons, short, so
    // the fields below keep their room.
    final large = stackButtons(context);
    final words = _payment([
      Semantics(
        header: true,
        child: Text(
          title,
          maxLines: large ? Sizes.payeeMaxLines : null,
          overflow: large ? TextOverflow.ellipsis : null,
          style: text.titleLarge,
        ),
      ),
      if (sourceLine != null && !large)
        Text(sourceLine!, style: text.bodySmall!.copyWith(color: colors.text2)),
    ]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The icons on the ends touch the margins, in line with the steps and
        // everything under them.
        Row(
          children: [
            if (onBack != null)
              IconButton(
                key: const ValueKey('split-step-back'),
                tooltip: l10n.splitStepBack,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: Space.minTarget,
                  height: Space.minTarget,
                ),
                alignment: AlignmentDirectional.centerStart,
                icon: backChevron,
                onPressed: onBack,
              ),
            Expanded(child: large ? const SizedBox.shrink() : words),
            if (!editing && canEditAmount)
              IconButton(
                key: const ValueKey('split-edit-amount'),
                tooltip: l10n.splitEditAmount,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: Space.minTarget,
                  height: Space.minTarget,
                ),
                alignment: AlignmentDirectional.centerEnd,
                icon: const Icon(Icons.edit_outlined),
                onPressed: onEdit,
              ),
            IconButton(
              key: const ValueKey('split-close'),
              tooltip: l10n.splitsClose,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints.tightFor(
                width: Space.minTarget,
                height: Space.minTarget,
              ),
              alignment: AlignmentDirectional.centerEnd,
              icon: const Icon(Icons.close_rounded),
              onPressed: onClose,
            ),
          ],
        ),
        if (large) words,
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
/// ([error], in the line's place) over a full-width "Save split".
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
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Reveal(
          child: message == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(bottom: Space.s8),
                  child: lineText,
                ),
        ),
        FincyButton(label: label, onPressed: onSave),
      ],
    );
  }
}

/// A face-sized blank while the server's people load, so the form is drawn
/// at once and nothing jumps when they arrive.
class SplitFacePlaceholder extends StatelessWidget {
  const SplitFacePlaceholder({super.key});

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: FincyCard(
      key: Key('split-chip-placeholder'),
      radius: Radii.pill,
      child: SizedBox(
        width: SplitsTokens.gridOrb,
        height: SplitsTokens.gridOrb,
      ),
    ),
  );
}

/// The popup's head, silk from edge to edge of the sheet. It is drawn wider and
/// taller than its place, so the sheet's clip takes the card's round corners.
class _SilkHead extends StatelessWidget {
  const _SilkHead({required this.pigment, required this.child});

  final Pigment pigment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // FincyBottomSheet's padding around its content.
    final side = MediaQuery.sizeOf(context).width < FrameTokens.narrowWidth
        ? Space.s16
        : Space.screen;
    const top = Space.s12 + Radii.card;
    return _Bleed(
      side: side + Radii.card,
      top: top,
      child: CoverCard(
        pigment: pigment,
        padding: EdgeInsets.fromLTRB(
          side + Radii.card,
          top + Space.s8,
          side + Radii.card,
          Space.screen,
        ),
        child: child,
      ),
    );
  }
}

/// Lays its child out [side] past both sides and [top] above its own box.
class _Bleed extends SingleChildRenderObjectWidget {
  const _Bleed({required this.side, required this.top, required super.child});

  final double side;
  final double top;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBleed(side, top);

  @override
  void updateRenderObject(BuildContext context, _RenderBleed renderObject) =>
      renderObject
        ..side = side
        ..top = top
        ..markNeedsLayout();
}

class _RenderBleed extends RenderShiftedBox {
  _RenderBleed(this.side, this.top) : super(null);

  double side;
  double top;

  @override
  void performLayout() {
    child!.layout(
      BoxConstraints.tightFor(width: constraints.maxWidth + 2 * side),
      parentUsesSize: true,
    );
    (child!.parentData! as BoxParentData).offset = Offset(-side, -top);
    size = constraints.constrain(
      Size(constraints.maxWidth, child!.size.height - top),
    );
  }
}

/// What system Back does inside the payment popup, which closes on Back
/// unless its form has a step to go back to.
class PopupBack {
  VoidCallback? step;

  static PopupBack? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PopupBackScope>()?.back;
}

class PopupBackScope extends InheritedWidget {
  const PopupBackScope({super.key, required this.back, required super.child});

  final PopupBack back;

  @override
  bool updateShouldNotify(PopupBackScope old) => back != old.back;
}
