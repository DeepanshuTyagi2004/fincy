import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';

/// Turns between [front] and [back] around the vertical axis: each half of
/// the turn takes [FincyDurations.flipHalf], and the faces swap at the edge.
/// Under reduced motion the faces cross-fade instead. The face that is not
/// showing takes no taps and has no semantics.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.showBack,
  });

  final Widget front;
  final Widget back;
  final bool showBack;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

const _frontKey = ValueKey('flip-front');
const _backKey = ValueKey('flip-back');

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn;

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(
      vsync: this,
      duration: FincyDurations.flipHalf * 2,
      value: widget.showBack ? 1 : 0,
    );
  }

  @override
  void didUpdateWidget(FlipCard old) {
    super.didUpdateWidget(old);
    if (old.showBack != widget.showBack) {
      widget.showBack ? _turn.forward() : _turn.reverse();
    }
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  Widget _face(Widget child, bool visible, Key key) => KeyedSubtree(
    key: key,
    child: IgnorePointer(
      ignoring: !visible,
      child: ExcludeSemantics(excluding: !visible, child: child),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final t = _turn.value;
        final onBack = t > .5;
        if (reduced) {
          return Stack(
            children: [
              Opacity(
                opacity: 1 - t,
                child: _face(widget.front, !onBack, _frontKey),
              ),
              Opacity(opacity: t, child: _face(widget.back, onBack, _backKey)),
            ],
          );
        }
        // 0..1 maps to 0..180 degrees; past the edge the back is shown
        // turned the other way so its content is not mirrored.
        final angle = t * math.pi;
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, FincyMotion.flipPerspective)
            ..rotateY(onBack ? angle - math.pi : angle),
          child: onBack
              ? _face(widget.back, true, _backKey)
              : _face(widget.front, true, _frontKey),
        );
      },
    );
  }
}
