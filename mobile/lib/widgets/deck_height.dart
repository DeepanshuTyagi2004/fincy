import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';
import '../app/theme/swipe_tokens.dart';

/// How far the box of a [DeckHeight] is from the height it is going to, for
/// the deck inside it. [value] is shown minus target: negative while the box
/// grows, positive while it shrinks, zero at rest. [ticks] fires as it moves.
class DeckLag {
  const DeckLag._(this._read, this.ticks);

  final double Function() _read;
  final Listenable ticks;

  double get value => _read();
}

/// Gives a [SwipeDeck] the [height] of the card on show, animated.
///
/// Only the box around the deck changes size from frame to frame: the deck
/// inside is always laid out at the final [height], so the card never lays
/// out again while the box grows or shrinks, and the builder never rebuilds
/// the deck (it is [child]). The box clips the bottom while it is smaller
/// than the deck; the sides and top stay open so a card can fly off past them.
/// Under reduced motion the height changes at once.
///
/// A card must not jump to the final height with it: the deck reads
/// [DeckHeight.lagOf] to size a resting card in step with the box, and a
/// leaving card keeps the height it had.
class DeckHeight extends StatefulWidget {
  const DeckHeight({super.key, required this.height, required this.child});

  final double height;
  final Widget child;

  /// The lag of the [DeckHeight] above [context]; null when there is none.
  static DeckLag? lagOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DeckHeightScope>()?.lag;

  @override
  State<DeckHeight> createState() => _DeckHeightState();
}

class _DeckHeightState extends State<DeckHeight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move;
  late final DeckLag _lag = DeckLag._(() => _shown - _target, _move);
  late double _from = widget.height;
  late double _target = widget.height;

  @override
  void initState() {
    super.initState();
    _move = AnimationController(vsync: this, value: 1);
  }

  /// The height of the box now.
  double get _shown =>
      _from + (_target - _from) * FincyCurves.emphasized.transform(_move.value);

  @override
  void didUpdateWidget(DeckHeight old) {
    super.didUpdateWidget(old);
    if (widget.height == _target) return;
    _from = _shown;
    _target = widget.height;
    _move.duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : FincyDurations.m;
    _move.forward(from: 0);
  }

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _DeckHeightScope(
      lag: _lag,
      child: AnimatedBuilder(
        animation: _move,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: _target,
          maxHeight: _target,
          child: widget.child,
        ),
        builder: (context, child) => SizedBox(
          height: _shown,
          child: ClipRect(
            clipper: _BottomClip(settled: _shown == _target),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _DeckHeightScope extends InheritedWidget {
  const _DeckHeightScope({required this.lag, required super.child});

  final DeckLag lag;

  @override
  bool updateShouldNotify(_DeckHeightScope old) => lag != old.lag;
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
