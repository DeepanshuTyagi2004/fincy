import 'package:flutter/material.dart';

import '../app/theme/control_themes.dart';
import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';

/// The tap behaviour every control shares: at least 48 dp, a small press scale
/// (none under reduced motion), dimmed when [dim] and a ring round it while it
/// has keyboard focus. It adds no semantics; the control says what it is.
class ControlTap extends StatefulWidget {
  const ControlTap({
    super.key,
    required this.onTap,
    required this.child,
    this.radius = Radii.control,
    this.dim = false,
    this.onLongPress,
  });

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget child;
  final double radius;
  final bool dim;

  @override
  State<ControlTap> createState() => _ControlTapState();
}

class _ControlTapState extends State<ControlTap> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final ring =
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final corner = BorderRadius.circular(widget.radius);
    return Opacity(
      opacity: widget.dim ? Opacities.disabled : 1,
      child: AnimatedScale(
        scale: _pressed && widget.onTap != null && !reduced
            ? FincyMotion.pressScale
            : 1,
        duration: reduced ? Duration.zero : FincyDurations.xs,
        curve: FincyCurves.standard,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: corner,
            border: ring
                ? Border.all(
                    color: colors.text,
                    width: ControlTokens.focusWidth,
                    strokeAlign: BorderSide.strokeAlignOutside,
                  )
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: widget.onTap,
              onLongPress: widget.onLongPress,
              borderRadius: corner,
              onHighlightChanged: (down) => setState(() => _pressed = down),
              onFocusChange: (on) => setState(() => _focused = on),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: Space.minTarget,
                  minHeight: Space.minTarget,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts the controls under it on the asking card: they read the same tokens,
/// taken from the card (its ground for the page, its text for the ink).
class OnAskCard extends StatelessWidget {
  const OnAskCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = context.fincyColors;
    final press = Color.lerp(c.ask, c.askInk, ControlTokens.askPress)!;
    final turned = c.copyWith(
      bg: c.ask,
      surface: c.ask,
      surface2: press,
      text: c.askInk,
      text2: c.askSoft,
      text3: c.askSoft,
      faint: c.askLine,
      line: c.askLine,
      accent: c.askInk,
      onAccent: c.ask,
      ask: c.bg,
      askInk: c.text,
      askSoft: c.text2,
      askLine: c.line,
    );
    return Theme(
      data: theme.copyWith(
        extensions: [turned],
        // Fields read the app's theme, not the extension: turn them too.
        inputDecorationTheme: ControlThemes.field(turned),
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: c.askInk,
          selectionColor: c.askLine,
          selectionHandleColor: c.askInk,
        ),
        textTheme: theme.textTheme.apply(
          bodyColor: c.askInk,
          displayColor: c.askInk,
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: c.askInk),
        child: IconTheme.merge(
          data: IconThemeData(color: c.askInk),
          child: child,
        ),
      ),
    );
  }
}
