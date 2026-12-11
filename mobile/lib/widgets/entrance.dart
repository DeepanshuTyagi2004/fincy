import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';

/// Screen entrance (MOTION.md §3): the child fades up 16 px, one
/// [FincyStagger.item] after the item before it ([index]). Under reduced
/// motion it is simply there.
///
/// The child is its own layer ([RepaintBoundary]): the entrance moves and
/// fades that layer without repainting it, and when something next to it
/// moves or resizes (Home's swipe decks) the page re-uses it instead of
/// painting it again every frame.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.index, required this.child});

  /// Position in reading order, 0 first.
  final int index;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  late Animation<double> _fade;
  late Animation<double> _move;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    }
    final delay = FincyStagger.entranceLead + FincyStagger.item * widget.index;
    final total = delay + FincyDurations.entranceMove;
    _controller.duration = total;
    double at(Duration d) => d.inMicroseconds / total.inMicroseconds;
    _fade = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        at(delay),
        at(delay + FincyDurations.entranceFade),
        curve: FincyCurves.standard,
      ),
    );
    _move = CurvedAnimation(
      parent: _controller,
      curve: Interval(at(delay), 1, curve: FincyCurves.emphasized),
    );
    if (_controller.value < 1) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _fade,
    child: AnimatedBuilder(
      animation: _move,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) => Transform.translate(
        offset: Offset(0, (1 - _move.value) * FincyMotion.entranceRise),
        child: child,
      ),
    ),
  );
}
