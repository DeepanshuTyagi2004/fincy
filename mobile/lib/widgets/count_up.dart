import 'package:fincy_engine/fincy_engine.dart' show Paise;
import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';

/// Counts an amount up (or down) to [value]: from 0 on first show, from the
/// old value after that (MOTION.md §3). 900 ms exponential ease out, landing
/// on [value] exactly. Under reduced motion it shows [value] at once.
class CountUp extends StatefulWidget {
  const CountUp({super.key, required this.value, required this.builder});

  final Paise value;

  /// Builds the display for the amount shown right now.
  final Widget Function(BuildContext context, Paise shown) builder;

  @override
  State<CountUp> createState() => _CountUpState();
}

class _CountUpState extends State<CountUp> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: FincyDurations.countUp,
  );
  late final Animation<double> _eased = CurvedAnimation(
    parent: _controller,
    curve: FincyCurves.countUp,
  );
  int _from = 0;
  bool _reduced = false;

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _controller.value = 1;
  }

  @override
  void didUpdateWidget(CountUp old) {
    super.didUpdateWidget(old);
    if (old.value == widget.value) return;
    _from = _shown(old.value).value;
    if (_reduced) {
      _controller.value = 1;
    } else {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// The amount at the current point of the animation; exactly [target] once
  /// it ends.
  Paise _shown(Paise target) {
    final t = _eased.value;
    if (t >= 1) return target;
    return Paise((_from + (target.value - _from) * t).round());
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _eased,
    builder: (context, _) => widget.builder(context, _shown(widget.value)),
  );
}
