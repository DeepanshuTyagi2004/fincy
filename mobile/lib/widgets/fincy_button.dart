import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

enum FincyButtonKind { primary, secondary, outline, text, destructive }

/// True when the text is large enough that buttons meant to sit side by side
/// should stack (see [TextScaling.stackButtons]).
bool stackButtons(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;

/// The Fincy button: a pill (`Sizes.button` tall) that scales on press
/// (MOTION.md §2, none under reduced motion). A null [onPressed] disables it.
class FincyButton extends StatefulWidget {
  const FincyButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = FincyButtonKind.primary,
    this.icon,
    this.leading,
    this.iconOnly = false,
    this.expand = true,
    this.busy = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FincyButtonKind kind;
  final IconData? icon;

  /// A widget in place of [icon], such as a brand mark.
  final Widget? leading;

  /// Show only the icon (or [leading]); [label] becomes what screen readers
  /// say. The button is then a square [Sizes.button] wide.
  final bool iconOnly;

  /// Fill the available width, as the design's buttons do. Set false inside a
  /// row or any parent with unbounded width.
  final bool expand;

  /// A running state: a spinner (none under reduced motion) before the label,
  /// full strength, and no taps. Give [label] the "in progress" wording.
  final bool busy;

  /// Same as [busy]; kept for callers written against the earlier name.
  final bool loading;

  @override
  State<FincyButton> createState() => _FincyButtonState();
}

class _FincyButtonState extends State<FincyButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final busy = widget.busy || widget.loading;
    final enabled = widget.onPressed != null && !busy;
    final reduced = MediaQuery.disableAnimationsOf(context);

    // Primary is the lit teal gradient and secondary a lit card (#80); outline
    // is that card with an accent ring and label (#184); the text and
    // destructive kinds stay clear.
    final clear = colors.bg.withValues(alpha: 0);
    final (lit, foreground, border) = switch (widget.kind) {
      FincyButtonKind.primary => (colors.litButton, colors.onAccent, clear),
      FincyButtonKind.secondary => (colors.litCard, colors.text, clear),
      FincyButtonKind.outline => (
        colors.litCard.withRing(colors.accent),
        colors.accent,
        clear,
      ),
      FincyButtonKind.text => (null, colors.accent, clear),
      FincyButtonKind.destructive => (null, colors.error, colors.error),
    };
    final style = Theme.of(context).textTheme.labelLarge!.copyWith(
      color: foreground,
      fontWeight: FontWeight.w600,
    );

    final button = Opacity(
      opacity: enabled || busy ? 1 : Opacities.disabled,
      child: AnimatedScale(
        scale: _pressed && enabled && !reduced ? FincyMotion.pressScale : 1,
        duration: reduced ? Duration.zero : FincyDurations.xs,
        curve: FincyCurves.standard,
        child: _Surface(
          lit: lit,
          border: border,
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            onHighlightChanged: (down) => setState(() => _pressed = down),
            borderRadius: BorderRadius.circular(Radii.button),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: Sizes.button,
                minWidth: widget.iconOnly ? Sizes.button : 0,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: widget.iconOnly ? Space.s12 : Space.s24,
                  vertical: Space.s12,
                ),
                child: Row(
                  mainAxisSize: widget.expand
                      ? MainAxisSize.max
                      : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (busy && !reduced)
                      ExcludeSemantics(
                        child: SizedBox.square(
                          dimension: Sizes.pillIcon,
                          child: CircularProgressIndicator(
                            strokeWidth: Sizes.spinnerStroke,
                            color: foreground,
                          ),
                        ),
                      )
                    else if (widget.leading case final leading?)
                      leading
                    else if (widget.icon != null)
                      Icon(widget.icon, color: foreground),
                    if (!widget.iconOnly) ...[
                      if ((busy && !reduced) ||
                          widget.leading != null ||
                          widget.icon != null)
                        const SizedBox(width: Space.s8),
                      Flexible(
                        child: Text(
                          widget.label,
                          textAlign: TextAlign.center,
                          style: style,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (!widget.iconOnly) return button;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: Tooltip(
        message: widget.label,
        excludeFromSemantics: true,
        child: button,
      ),
    );
  }
}

/// A lit box ([FincyCard] in [lit]'s colours) or, for the clear kinds, a
/// transparent button outlined in [border], both with [Radii.button] corners.
class _Surface extends StatelessWidget {
  const _Surface({
    required this.lit,
    required this.border,
    required this.child,
  });

  final LitStyle? lit;
  final Color border;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final lit = this.lit;
    final ink = Material(
      type: MaterialType.transparency,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.button),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
    return lit == null
        ? ink
        : FincyCard(style: lit, radius: Radii.button, child: ink);
  }
}
