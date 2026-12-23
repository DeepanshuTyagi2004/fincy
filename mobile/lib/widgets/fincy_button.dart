import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'control_tap.dart';

enum FincyButtonKind { primary, secondary, outline, text, destructive }

/// True when the text is large enough that buttons meant to sit side by side
/// should stack (see [TextScaling.stackButtons]).
bool stackButtons(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;

/// The Fincy button: a pill ([ControlTokens.buttonHeight] tall) that scales on
/// press (MOTION.md §2, none under reduced motion). Primary is filled ink,
/// secondary a quiet outline, outline an ink outline, text bare and
/// destructive a quiet outline with a red label. A null [onPressed] disables
/// it.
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
    this.shown,
  });

  /// Shorter words to draw where [label] does not fit; screen readers still
  /// say [label].
  final String? shown;

  final String label;
  final VoidCallback? onPressed;
  final FincyButtonKind kind;
  final IconData? icon;

  /// A widget in place of [icon], such as a brand mark.
  final Widget? leading;

  /// Show only the icon (or [leading]); [label] becomes what screen readers
  /// say. The button is then a square [ControlTokens.buttonHeight] wide.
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
  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final busy = widget.busy || widget.loading;
    final enabled = widget.onPressed != null && !busy;
    final reduced = MediaQuery.disableAnimationsOf(context);

    final clear = colors.page.withValues(alpha: 0);
    final (fill, foreground, border) = switch (widget.kind) {
      FincyButtonKind.primary => (colors.text, colors.page, colors.text),
      FincyButtonKind.secondary => (clear, colors.text, colors.faint),
      FincyButtonKind.outline => (clear, colors.text, colors.text),
      FincyButtonKind.text => (clear, colors.text, clear),
      FincyButtonKind.destructive => (clear, colors.danger, colors.faint),
    };
    final style = Theme.of(
      context,
    ).textTheme.labelLarge!.copyWith(color: foreground);

    final button = ControlTap(
      onTap: enabled ? widget.onPressed : null,
      dim: !enabled && !busy,
      radius: Radii.button,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: fill,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.button),
            side: BorderSide(color: border),
          ),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: ControlTokens.buttonHeight,
            minWidth: widget.iconOnly ? ControlTokens.buttonHeight : 0,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: widget.iconOnly
                  ? Space.s12
                  : widget.kind == FincyButtonKind.text
                  ? Space.s8
                  : ControlTokens.buttonPadding,
              vertical: Space.s12,
            ),
            child: Row(
              mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy && !reduced)
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: ControlTokens.smallIcon,
                      child: CircularProgressIndicator(
                        strokeWidth: Sizes.spinnerStroke,
                        color: foreground,
                      ),
                    ),
                  )
                else if (widget.leading case final leading?)
                  leading
                else if (widget.icon != null)
                  Icon(
                    widget.icon,
                    size: ControlTokens.smallIcon,
                    color: foreground,
                  ),
                if (!widget.iconOnly) ...[
                  if ((busy && !reduced) ||
                      widget.leading != null ||
                      widget.icon != null)
                    const SizedBox(width: Space.s8),
                  Flexible(
                    child: Text(
                      widget.shown ?? widget.label,
                      semanticsLabel: widget.shown == null
                          ? null
                          : widget.label,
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
    );
    if (!widget.iconOnly) {
      return Semantics(button: true, enabled: enabled, child: button);
    }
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
