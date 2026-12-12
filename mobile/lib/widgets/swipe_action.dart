import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

/// Swipe a row left to reveal an action panel (a plain lit dark box with
/// [icon] and [label] in [color], #184, #190); past [commitFraction] of the width, or on a fast fling, it is
/// back at rest and calls [onTrigger]. A rightward or mostly vertical drag is
/// left to the scroll view.
class SwipeAction extends StatefulWidget {
  const SwipeAction({
    super.key,
    required this.child,
    required this.enabled,
    required this.onTrigger,
    required this.icon,
    required this.label,
    required this.color,
    this.verticalInset = 0,
  });

  final Widget child;
  final bool enabled;
  final VoidCallback onTrigger;
  final IconData icon;
  final String label;

  /// Ring, icon and label colour.
  final Color color;

  /// Gap above and below the panel, so it reads as a pill behind a row.
  final double verticalInset;

  /// Share of the width that commits the swipe.
  static const double commitFraction = .3;

  /// A leftward fling faster than this commits at any distance (px/s).
  static const double flingVelocity = 700;

  @override
  State<SwipeAction> createState() => _SwipeActionState();
}

class _SwipeActionState extends State<SwipeAction>
    with SingleTickerProviderStateMixin {
  // Leftward travel in logical px, 0 at rest.
  late final AnimationController _travel;
  double _width = 0;

  // The last touch was cancelled by the system (not lifted): it triggers
  // nothing, whatever the distance.
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _travel = AnimationController.unbounded(vsync: this);
  }

  @override
  void dispose() {
    _travel.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d) {
    _travel
      ..stop()
      ..value = (_travel.value - d.delta.dx).clamp(0, _width);
  }

  @override
  void didUpdateWidget(SwipeAction old) {
    super.didUpdateWidget(old);
    // A row switched off mid-swipe must not stay pulled open.
    if (!widget.enabled && _travel.value != 0) {
      _travel
        ..stop()
        ..value = 0;
    }
  }

  void _end(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (_cancelled) return _springBack(0);
    final commit =
        _travel.value >= _width * SwipeAction.commitFraction ||
        v < -SwipeAction.flingVelocity;
    if (commit) {
      HapticFeedback.lightImpact();
      // Back at rest before the drawer covers the page: a covering route
      // pauses tickers, so a spring left running would strand the panel.
      _travel
        ..stop()
        ..value = 0;
      widget.onTrigger();
      return;
    }
    _springBack(v);
  }

  void _springBack(double v) {
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _travel.value = 0;
      return;
    }
    _travel
        .animateWith(
          SpringSimulation(
            SpringDescription.withDampingRatio(
              mass: 1,
              stiffness: 400,
              ratio: 1,
            ),
            _travel.value,
            0,
            // A rightward fling must not carry the row past rest.
            math.max(0, -v),
          ),
        )
        // The spring stops within its tolerance, a hair above 0: land on 0
        // exactly so no sliver of the panel is left showing.
        .whenCompleteOrCancel(() {
          if (mounted && _travel.value < 1) _travel.value = 0;
        });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      onPointerDown: (_) => _cancelled = false,
      onPointerCancel: (_) => _cancelled = true,
      behavior: HitTestBehavior.translucent,
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        gestures: {
          _LeftSwipeRecognizer:
              GestureRecognizerFactoryWithHandlers<_LeftSwipeRecognizer>(
                _LeftSwipeRecognizer.new,
                (r) => r
                  ..onUpdate = _update
                  ..onEnd = _end
                  ..onCancel = () => _springBack(0),
              ),
        },
        child: LayoutBuilder(
          builder: (context, box) {
            _width = box.maxWidth;
            return ClipRect(
              child: AnimatedBuilder(
                animation: _travel,
                // passthrough: the child keeps its parent's width constraints
                // (a loose Stack shrank the payment hero to its content and
                // left-aligned it).
                builder: (context, child) => Stack(
                  fit: StackFit.passthrough,
                  children: [
                    // Under a pixel the panel is not drawn at all.
                    if (_travel.value >= 1)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: ExcludeSemantics(
                            child: Container(
                              width: _travel.value,
                              margin: EdgeInsets.symmetric(
                                vertical: widget.verticalInset,
                              ),
                              child: FincyCard(
                                // Plain lit card, no coloured ring: only the
                                // icon and label carry [color] (owner, device
                                // check 2026-12-12).
                                style: context.fincyColors.litCard,
                                padding: const EdgeInsets.only(
                                  right: Space.s24,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  // Clipped to the panel and faded in with the
                                  // drag, so a short swipe never leaves the
                                  // label showing outside the panel.
                                  child: Opacity(
                                    opacity:
                                        (_travel.value /
                                                (_width *
                                                    SwipeAction.commitFraction))
                                            .clamp(0.0, 1.0),
                                    child: ClipRect(
                                      child: OverflowBox(
                                        alignment: Alignment.centerRight,
                                        minWidth: 0,
                                        maxWidth: double.infinity,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              widget.icon,
                                              color: widget.color,
                                            ),
                                            const SizedBox(width: Space.s8),
                                            Text(
                                              widget.label,
                                              maxLines: 1,
                                              softWrap: false,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .labelLarge!
                                                  .copyWith(
                                                    color: widget.color,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Transform.translate(
                      offset: Offset(-_travel.value, 0),
                      child: child,
                    ),
                  ],
                ),
                child: widget.child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A leftward horizontal drag that starts only after 18 px of travel with
/// |dx| above twice |dy|; anything else loses to the scroll view.
class _LeftSwipeRecognizer extends HorizontalDragGestureRecognizer {
  _LeftSwipeRecognizer() : super(debugOwner: null);

  Offset _moved = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _moved = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _moved += event.delta;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      _moved.dx < 0 &&
      _moved.dx.abs() > kTouchSlop &&
      _moved.dx.abs() > 2 * _moved.dy.abs();
}
