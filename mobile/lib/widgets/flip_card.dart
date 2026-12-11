import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';

/// Turns between [front] and [back] around the vertical axis: each half of
/// the turn takes [FincyDurations.flipHalf], and the faces swap at the edge.
/// Under reduced motion the faces cross-fade instead. The face that is not
/// showing takes no taps, no focus and has no semantics, and starts fresh
/// (no typed text) the next time it shows.
///
/// Each face is its own layer while it turns or fades, so a frame of the
/// turn moves that layer and never repaints the face.
///
/// [keepHidden] keeps the face that is not showing laid out (offstage, not
/// painted), so a face that reports its size ([QuestionCard]'s) is measured
/// before the turn starts, and the turn never builds a face at its edge.
/// Leave it off for a face that is costly to build (Full view's list of every
/// category): each card would build it up front.
class FlipCard extends StatefulWidget {
  const FlipCard({
    super.key,
    required this.front,
    required this.back,
    required this.showBack,
    this.keepHidden = false,
  });

  final Widget front;
  final Widget back;
  final bool showBack;
  final bool keepHidden;

  @override
  State<FlipCard> createState() => _FlipCardState();
}

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn;
  late final Animation<double> _frontFade = ReverseAnimation(_turn);

  /// Bumped when a face has turned away, so it shows fresh the next time.
  int _frontLife = 0;
  int _backLife = 0;

  @override
  void initState() {
    super.initState();
    _turn = AnimationController(
      vsync: this,
      duration: FincyDurations.flipHalf * 2,
      value: widget.showBack ? 1 : 0,
    )..addStatusListener(_turned);
  }

  /// A finished turn resets the face it turned away from.
  void _turned(AnimationStatus status) {
    if (status == AnimationStatus.completed) setState(() => _frontLife++);
    if (status == AnimationStatus.dismissed) setState(() => _backLife++);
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

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return AnimatedBuilder(
      animation: _turn,
      builder: (context, _) {
        final t = _turn.value;
        final onBack = t > .5;
        if (reduced) {
          // Both faces stay in the tree while they cross-fade; the fade only
          // changes each face's layer opacity.
          return Stack(
            children: [
              _face(
                widget.front,
                front: true,
                active: !onBack,
                shown: true,
                motion: (child) =>
                    FadeTransition(opacity: _frontFade, child: child),
              ),
              _face(
                widget.back,
                front: false,
                active: onBack,
                shown: true,
                motion: (child) => FadeTransition(opacity: _turn, child: child),
              ),
            ],
          );
        }
        // 0..1 maps to 0..180 degrees; past the edge the back is shown
        // turned the other way so its content is not mirrored.
        final angle = t * math.pi;
        Widget turn(Widget child) => Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, FincyMotion.flipPerspective)
            ..rotateY(onBack ? angle - math.pi : angle),
          child: child,
        );
        if (!widget.keepHidden) {
          return onBack
              ? _face(
                  widget.back,
                  front: false,
                  active: true,
                  shown: true,
                  motion: turn,
                )
              : _face(
                  widget.front,
                  front: true,
                  active: true,
                  shown: true,
                  motion: turn,
                );
        }
        return Stack(
          fit: StackFit.passthrough,
          children: [
            _face(
              widget.front,
              front: true,
              active: !onBack,
              shown: !onBack,
              motion: turn,
            ),
            _face(
              widget.back,
              front: false,
              active: onBack,
              shown: onBack,
              motion: turn,
            ),
          ],
        );
      },
    );
  }

  /// One face. [active]: it takes taps, focus and semantics. [shown]: it is
  /// painted; a face kept but not shown is laid out offstage with its tickers
  /// off. [motion] turns or fades the face's own layer.
  Widget _face(
    Widget child, {
    required bool front,
    required bool active,
    required bool shown,
    required Widget Function(Widget child) motion,
  }) => KeyedSubtree(
    key: ValueKey((
      front ? 'flip-front' : 'flip-back',
      front ? _frontLife : _backLife,
    )),
    child: Visibility(
      visible: shown,
      maintainState: true,
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: ExcludeFocus(
            excluding: !active,
            child: motion(RepaintBoundary(child: child)),
          ),
        ),
      ),
    ),
  );
}
