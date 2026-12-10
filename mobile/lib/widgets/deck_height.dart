import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';
import '../app/theme/swipe_tokens.dart';

/// Gives a [SwipeDeck] the [height] of the card on show, animated.
///
/// Only the box around the deck changes size from frame to frame: the deck
/// inside is always laid out at the final [height], so the card never lays
/// out again while the box grows or shrinks, and the builder never rebuilds
/// the deck (it is [child]). The box clips the bottom while it is smaller
/// than the deck; the sides and top stay open so a card can fly off past them.
/// Under reduced motion the height changes at once.
class DeckHeight extends StatelessWidget {
  const DeckHeight({super.key, required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: height),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : FincyDurations.m,
      curve: FincyCurves.emphasized,
      child: child,
      builder: (context, shown, child) => SizedBox(
        height: shown,
        child: ClipRect(
          clipper: _BottomClip(settled: shown == height),
          child: OverflowBox(
            alignment: Alignment.topCenter,
            minHeight: height,
            maxHeight: height,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Shut at the bottom edge while the box is still moving (a taller card must
/// not draw over what is below). At rest the box has the card's size, so the
/// clip reaches the card's shadow: nothing of the card is cut. The box takes
/// no touches outside its own bounds either way.
class _BottomClip extends CustomClipper<Rect> {
  const _BottomClip({required this.settled});

  final bool settled;

  @override
  Rect getClip(Size size) {
    final reach = size.width * SwipeTokens.clipReach;
    final bottom = size.height + (settled ? SwipeTokens.shadowReach : 0);
    return Rect.fromLTRB(-reach, -reach, size.width + reach, bottom);
  }

  @override
  bool shouldReclip(_BottomClip old) => old.settled != settled;
}
