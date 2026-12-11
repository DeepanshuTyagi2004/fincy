import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../app/theme/swipe_tokens.dart';

/// How far the cards of a [DeckHeight] are from the height they are going
/// to, for the deck inside it. [value] is shown minus target: negative while
/// the cards grow, positive while they shrink, zero at rest. [ticks] fires as
/// they move. The [DeckHeight.footer] is not part of it: the cards keep their
/// size while only the room under them opens or closes.
class DeckLag {
  const DeckLag._(this._read, this.ticks);

  final double Function() _read;
  final Listenable ticks;

  double get value => _read();
}

/// Gives a [SwipeDeck] the [height] of the card on show, plus [footer] room
/// under the cards (a blocked-swipe hint), each moving on its own spring.
///
/// Only the box around the deck changes size from frame to frame: the deck
/// inside is always laid out at the final height, so the card's content
/// never lays out again while the box grows or shrinks, and the builder
/// never rebuilds the deck (it is [child]). The box clips the bottom while it
/// is moving; the sides and top stay open so a card can fly off past them.
///
/// The height moves on a critically damped spring
/// ([SwipeTokens.deckStiffness]): it starts gently, never overshoots, and a
/// new target mid-move carries on from the current height and speed instead
/// of restarting (no kink). Under reduced motion it changes at once.
///
/// A null [height] is not known yet (the card has not reported its size):
/// the box keeps the height it has and moves once, to the measured height,
/// never to a guess and back. Before any height is known the deck is laid
/// out at [fallback] (so its card can measure itself) inside a box of no
/// height, and the first known height shows at once.
///
/// A card must not jump to the final height with it: the deck reads
/// [DeckHeight.lagOf] to size a resting card in step with the box, and a
/// leaving card keeps the height it had.
class DeckHeight extends StatefulWidget {
  const DeckHeight({
    super.key,
    required this.height,
    required this.child,
    this.footer = 0,
    this.fallback = 0,
  });

  final double? height;
  final double footer;
  final double fallback;
  final Widget child;

  /// The lag of the [DeckHeight] above [context]; null when there is none.
  static DeckLag? lagOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DeckHeightScope>()?.lag;

  @override
  State<DeckHeight> createState() => _DeckHeightState();
}

final _spring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: SwipeTokens.deckStiffness,
  ratio: SwipeTokens.deckDamping,
);

class _DeckHeightState extends State<DeckHeight> with TickerProviderStateMixin {
  // Unbounded: a spring that carries speed into a retarget may pass a value
  // a bounded controller would clamp and hold.
  late final _cards = AnimationController.unbounded(vsync: this);
  late final _room = AnimationController.unbounded(vsync: this);
  // No lag before a height is known: the deck is laid out at the fallback.
  late final DeckLag _lag = DeckLag._(
    () => _known ? _cards.value - _cardsTarget : 0,
    _cards,
  );
  late final Listenable _moves = Listenable.merge([_cards, _room]);

  late bool _known = widget.height != null;
  late double _cardsTarget = widget.height ?? widget.fallback;
  late double _roomTarget = widget.footer;

  @override
  void initState() {
    super.initState();
    _cards.value = widget.height ?? 0;
    _room.value = _roomTarget;
  }

  @override
  void didUpdateWidget(DeckHeight old) {
    super.didUpdateWidget(old);
    final height = widget.height;
    if (height == null) {
      // Not measured yet: hold the height there is. Only the placeholder
      // layout follows a new fallback.
      if (!_known) _cardsTarget = widget.fallback;
    } else if (!_known) {
      // The first real height: nothing was shown before it, so no motion.
      _known = true;
      _cardsTarget = height;
      _cards.value = height;
    } else if (height != _cardsTarget) {
      _cardsTarget = height;
      _move(_cards, height);
    }
    if (widget.footer != _roomTarget) {
      _roomTarget = widget.footer;
      _move(_room, widget.footer);
    }
  }

  /// Springs [c] to [to] from where it is, at the speed it has.
  void _move(AnimationController c, double to) {
    if (MediaQuery.disableAnimationsOf(context)) {
      c.value = to;
      return;
    }
    final sim = SpringSimulation(
      _spring,
      c.value,
      to,
      c.velocity,
      tolerance: SwipeTokens.deckSettle,
    );
    // A settled spring is within its tolerance, not on the target: snap the
    // last tenth of a dp. A newer target cancels this one, which then never
    // completes.
    c.animateWith(sim).then((_) => c.value = to);
  }

  @override
  void dispose() {
    _cards.dispose();
    _room.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _DeckHeightScope(
      lag: _lag,
      child: AnimatedBuilder(
        animation: _moves,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: _cardsTarget + _roomTarget,
          maxHeight: _cardsTarget + _roomTarget,
          child: widget.child,
        ),
        builder: (context, child) {
          final cards = _cards.value;
          final room = _room.value;
          final settled =
              _known && cards == _cardsTarget && room == _roomTarget;
          return SizedBox(
            height: math.max(0.0, cards) + math.max(0.0, room),
            child: ClipRect(
              clipper: _BottomClip(settled: settled),
              child: child,
            ),
          );
        },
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
