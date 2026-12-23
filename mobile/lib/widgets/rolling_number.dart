import 'package:flutter/material.dart';

import '../app/theme/number_tokens.dart';

/// A number whose digits roll like a car's counter when [text] changes. It is
/// still on first sight and under reduced motion; a screen reader hears
/// [text] as one value.
///
/// `RollingNumber(formatRupees(total), style: FincyType.n74)`
class RollingNumber extends StatelessWidget {
  const RollingNumber(this.text, {super.key, this.style, this.semanticsLabel});

  final String text;
  final TextStyle? style;
  final String? semanticsLabel;

  static const int _digits = 10;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final full = DefaultTextStyle.of(context).style.merge(style);
    final measure = TextPainter(
      text: TextSpan(text: '0', style: full),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final cell = measure.size;
    measure.dispose();
    final characters = text.split('');
    return Semantics(
      label: semanticsLabel ?? text,
      excludeSemantics: true,
      // Big figures shrink to their box rather than spill.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            for (final (i, character) in characters.indexed)
              // Keyed from the right, so units stay units as digits appear.
              KeyedSubtree(
                key: ValueKey(characters.length - i),
                child: int.tryParse(character) == null
                    ? Text(character, style: full)
                    : _wheel(int.parse(character), full, cell, still),
              ),
          ],
        ),
      ),
    );
  }

  Widget _wheel(int digit, TextStyle style, Size cell, bool still) =>
      SizedBox.fromSize(
        size: cell,
        child: ClipRect(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: digit.toDouble()),
            duration: still ? Duration.zero : RollingTokens.roll,
            curve: RollingTokens.curve,
            builder: (context, at, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (var n = 0; n < _digits; n++)
                  if ((n - at).abs() < 1)
                    Positioned(
                      top: (n - at) * cell.height,
                      left: 0,
                      right: 0,
                      child: Text(
                        '$n',
                        style: style,
                        textAlign: TextAlign.center,
                      ),
                    ),
              ],
            ),
          ),
        ),
      );
}
