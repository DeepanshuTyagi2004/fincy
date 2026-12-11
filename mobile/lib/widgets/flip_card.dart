import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../app/theme/fincy_motion.dart';

/// Turns between [front] and [back] around the vertical axis: each half of
/// the turn takes [FincyDurations.flipHalf], and the faces swap at the edge.
/// Under reduced motion the faces cross-fade instead. The face that is not
/// showing takes no taps and has no semantics, and drops focus at the edge. The back starts
/// fresh (no typed search) the next time it shows.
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

const _frontKey = ValueKey('flip-front');

class _FlipCardState extends State<FlipCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _turn;
  late final Animation<double> _frontFade = ReverseAnimation(_turn);
  final _frontFocus = FocusScopeNode(debugLabel: 'flip-front');
  final _backFocus = FocusScopeNode(debugLabel: 'flip-back');

  /// The back is the face that shows (past the edge of the turn).
  late bool _onBack;

  /// Bumped once the back has turned away, so it shows fresh (no typed
  /// search) the next time. The front has no state worth resetting.
  int _backLife = 0;

  @override
  void initState() {
    super.initState();
    _onBack = widget.showBack;
    _turn =
        AnimationController(
            vsync: this,
            duration: FincyDurations.flipHalf * 2,
            value: widget.showBack ? 1 : 0,
          )
          ..addListener(_edge)
          ..addStatusListener(_turned);
  }

  /// At the edge the face turning away drops focus (and the keyboard).
  void _edge() {
    final onBack = _turn.value > .5;
    if (onBack == _onBack) return;
    _onBack = onBack;
    final hidden = onBack ? _frontFocus : _backFocus;
    if (hidden.hasFocus) hidden.unfocus();
  }

  /// A turn back to the front resets the back, once nothing moves (or after
  /// [FincyDurations.l] if something keeps moving, an ambient loop say):
  /// building it at once would land mid-motion, while the deck still resizes.
  void _turned(AnimationStatus status) {
    if (status == AnimationStatus.dismissed) _resetBackWhenStill(null);
  }

  void _resetBackWhenStill(Duration? since) {
    WidgetsBinding.instance.addPostFrameCallback((now) {
      if (!mounted || !_turn.isDismissed) return;
      final start = since ?? now;
      final still = SchedulerBinding.instance.transientCallbackCount == 0;
      if (still || now - start >= FincyDurations.l) {
        setState(() => _backLife++);
      } else {
        _resetBackWhenStill(start);
      }
    });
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
    _frontFocus.dispose();
    _backFocus.dispose();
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
    key: front ? _frontKey : ValueKey(('flip-back', _backLife)),
    // Tickers stay on (`maintainAnimation`): toggling TickerMode at the edge
    // would rebuild and lay out the faces' content mid-turn, while the deck
    // still resizes. [_edge] also drops focus by hand, though Visibility's own
    // ExcludeFocus covers it.
    child: Visibility(
      visible: shown,
      maintainState: true,
      maintainAnimation: true,
      child: IgnorePointer(
        ignoring: !active,
        child: ExcludeSemantics(
          excluding: !active,
          child: FocusScope(
            node: front ? _frontFocus : _backFocus,
            child: motion(RepaintBoundary(child: child)),
          ),
        ),
      ),
    ),
  );
}
