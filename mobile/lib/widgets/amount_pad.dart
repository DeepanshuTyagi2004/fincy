import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/number_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'amount_calc.dart';

/// The number pad with the calculator key at its right (`c-keypad` option 5).
/// A tap on that key morphs it into the four sign keys and shrinks it to the
/// bottom; a second tap goes back, from wherever it has got to. It only sends
/// keys: the owner holds the [AmountCalc].
///
/// `AmountPad(onKey: (key) => setState(() => calc = calc.press(key)))`
class AmountPad extends StatefulWidget {
  const AmountPad({super.key, required this.onKey, this.initiallyOpen = false});

  /// A digit, `.` or one of [CalcKeys].
  final ValueChanged<String> onKey;

  /// Show the signs at once.
  final bool initiallyOpen;

  @override
  State<AmountPad> createState() => _AmountPadState();
}

class _AmountPadState extends State<AmountPad>
    with SingleTickerProviderStateMixin {
  static const _digits = [
    ['1', '2', '3'],
    ['4', '5', '6'],
    ['7', '8', '9'],
    ['.', '0', CalcKeys.backspace],
  ];

  late bool _open = widget.initiallyOpen;
  late final AnimationController _morph = AnimationController(
    vsync: this,
    duration: KeypadTokens.morph,
    value: widget.initiallyOpen ? 1 : 0,
  );

  @override
  void dispose() {
    _morph.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _open = !_open);
    final to = _open ? 1.0 : 0.0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _morph.value = to;
    } else {
      // From the current value, so a tap midway turns back without a jump.
      _morph.animateTo(to, curve: KeypadTokens.curve);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    const height =
        KeypadTokens.rows * KeypadTokens.keyHeight +
        (KeypadTokens.rows - 1) * KeypadTokens.gap;
    // Shut, the calculator key is the whole side. Open, it is one of five
    // equal keys under the four signs.
    const fifth =
        (height - KeypadTokens.rows * KeypadTokens.gap) /
        (KeypadTokens.rows + 1);
    final digits = Column(
      children: [
        for (final (i, row) in _digits.indexed) ...[
          if (i > 0) const SizedBox(height: KeypadTokens.gap),
          SizedBox(
            height: KeypadTokens.keyHeight,
            child: Row(
              children: [
                for (final (j, key) in row.indexed) ...[
                  if (j > 0) const SizedBox(width: KeypadTokens.gap),
                  Expanded(child: _digit(key, l10n)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
    final signLabels = [
      l10n.calcDivide,
      l10n.calcMultiply,
      l10n.calcSubtract,
      l10n.calcAdd,
    ];
    return SizedBox(
      height: height,
      child: AnimatedBuilder(
        animation: _morph,
        child: digits,
        builder: (context, digits) {
          final v = _morph.value;
          final side = ui.lerpDouble(
            KeypadTokens.sideShut,
            KeypadTokens.sideOpen,
            v,
          )!;
          return Stack(
            children: [
              Positioned.fill(right: side + KeypadTokens.gap, child: digits!),
              if (v > 0)
                Positioned(
                  key: const ValueKey('amount-pad-signs'),
                  top: 0,
                  right: 0,
                  width: side,
                  height: height - fifth - KeypadTokens.gap,
                  child: IgnorePointer(
                    ignoring: !_open,
                    child: ExcludeSemantics(
                      excluding: !_open,
                      child: Column(
                        children: [
                          for (final (i, sign) in CalcKeys.signs.indexed) ...[
                            if (i > 0) const SizedBox(height: KeypadTokens.gap),
                            Expanded(child: _sign(i, sign, signLabels[i], v)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                key: const ValueKey('amount-pad-calc'),
                top: ui.lerpDouble(0, height - fifth, v),
                bottom: 0,
                right: 0,
                width: side,
                child: _Key(
                  label: l10n.calcTitle,
                  expanded: _open,
                  filled: true,
                  onTap: _toggle,
                  child: const Icon(Icons.calculate_outlined),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _digit(String key, AppLocalizations l10n) {
    final erase = key == CalcKeys.backspace;
    return _Key(
      key: ValueKey('amount-key-$key'),
      label: erase ? l10n.calcDelete : key,
      onTap: () => widget.onKey(key),
      child: erase
          ? const Icon(Icons.backspace_outlined)
          : Text(key, style: FincyType.say26),
    );
  }

  /// The sign [index] from the top, at [morph] of the way open. The lowest
  /// arrives first.
  Widget _sign(int index, String sign, String label, double morph) {
    final count = CalcKeys.signs.length;
    final wait = (count - 1 - index) * KeypadTokens.stagger;
    final t = ((morph - wait) / (1 - (count - 1) * KeypadTokens.stagger)).clamp(
      0.0,
      1.0,
    );
    Widget key = _Key(
      key: ValueKey('amount-key-$sign'),
      label: label,
      filled: true,
      onTap: () => widget.onKey(sign),
      child: Text(sign, style: FincyType.say26),
    );
    if (t < 1) {
      final blur = KeypadTokens.signBlur * (1 - t);
      key = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: FractionalTranslation(
          translation: Offset(0, KeypadTokens.signDrop * (1 - t)),
          child: Transform.scale(
            scaleY: ui.lerpDouble(KeypadTokens.signStretch, 1, t),
            child: key,
          ),
        ),
      );
    }
    return Opacity(opacity: t, child: key);
  }
}

class _Key extends StatelessWidget {
  const _Key({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
    this.filled = false,
    this.expanded,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;
  final bool filled;
  final bool? expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final radius = BorderRadius.circular(KeypadTokens.radius);
    return Semantics(
      button: true,
      label: label,
      expanded: expanded,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        type: filled ? MaterialType.canvas : MaterialType.transparency,
        color: filled ? colors.press : null,
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(Space.s4),
              // Large text shrinks to the key instead of spilling.
              child: FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
        ),
      ),
    );
  }
}
