import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';

enum FincyButtonKind { primary, secondary, text, destructive }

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
    this.expand = true,
    this.busy = false,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final FincyButtonKind kind;
  final IconData? icon;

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

    final (fill, foreground, border) = switch (widget.kind) {
      FincyButtonKind.primary => (
        colors.accent,
        colors.onAccent,
        colors.accent,
      ),
      FincyButtonKind.secondary => (
        colors.glass,
        colors.text,
        colors.glassLine,
      ),
      FincyButtonKind.text => (
        colors.bg.withValues(alpha: 0),
        colors.accent,
        colors.bg.withValues(alpha: 0),
      ),
      FincyButtonKind.destructive => (
        colors.bg.withValues(alpha: 0),
        colors.error,
        colors.error,
      ),
    };
    final style = Theme.of(context).textTheme.labelLarge!.copyWith(
      color: foreground,
      fontWeight: FontWeight.w600,
    );

    return Opacity(
      opacity: enabled || busy ? 1 : Opacities.disabled,
      child: AnimatedScale(
        scale: _pressed && enabled && !reduced ? FincyMotion.pressScale : 1,
        duration: reduced ? Duration.zero : FincyDurations.xs,
        curve: FincyCurves.standard,
        child: Material(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.pill),
            side: BorderSide(color: border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? widget.onPressed : null,
            onHighlightChanged: (down) => setState(() => _pressed = down),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.button),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s24,
                  vertical: Space.s12,
                ),
                child: Row(
                  mainAxisSize: widget.expand
                      ? MainAxisSize.max
                      : MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (busy && !reduced) ...[
                      ExcludeSemantics(
                        child: SizedBox.square(
                          dimension: Sizes.pillIcon,
                          child: CircularProgressIndicator(
                            strokeWidth: Sizes.spinnerStroke,
                            color: foreground,
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                    ] else if (widget.icon != null) ...[
                      Icon(widget.icon, color: foreground),
                      const SizedBox(width: Space.s8),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        textAlign: TextAlign.center,
                        style: style,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
