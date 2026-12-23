import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';

/// A short tip in an ink bubble with a tail that points down at the thing it
/// is about. [tail] is how far from the start edge the tail sits. Screen
/// readers hear it as it appears.
class HintBubble extends StatelessWidget {
  const HintBubble(
    this.text, {
    super.key,
    this.tail = FrameTokens.hintArrowStart,
  });

  final String text;
  final double tail;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Semantics(
      liveRegion: true,
      container: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FrameTokens.hintMaxWidth),
        child: Padding(
          // Room for the tail under the bubble.
          padding: const EdgeInsets.only(bottom: FrameTokens.hintTail),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PositionedDirectional(
                start: tail,
                bottom: 1 - FrameTokens.hintTail,
                child: Transform.rotate(
                  angle: math.pi / 4,
                  child: ColoredBox(
                    color: colors.text,
                    child: const SizedBox.square(
                      dimension: FrameTokens.hintArrow,
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.text,
                  borderRadius: BorderRadius.circular(FrameTokens.hintRadius),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: FrameTokens.hintPadX,
                    vertical: FrameTokens.hintPadY,
                  ),
                  child: Text(
                    text,
                    style: FincyType.sized(FincyType.p, FrameTokens.hintText)
                        .copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.page,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
