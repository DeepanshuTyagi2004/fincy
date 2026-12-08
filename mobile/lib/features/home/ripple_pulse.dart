import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/clock.dart';
import '../../app/ripple.dart';
import '../../app/theme/fincy_motion.dart';

/// Where each Home element sits in the ripple: the orb first, then the
/// month calendar, then the recent row, one `FincyDurations.rippleStep` apart.
abstract final class RippleStep {
  static const orb = 0;
  static const calendar = 1;
  static const recent = 2;
}

/// Lights its child for `FincyDurations.rippleHold` when the money ripple
/// reaches it, [step] steps after the event. [builder] gets whether it is lit.
/// Under reduced motion nothing pulses. [matches] limits it to events that
/// concern this element.
class RipplePulse extends ConsumerStatefulWidget {
  const RipplePulse({
    super.key,
    required this.step,
    required this.builder,
    this.matches,
  });

  final int step;
  final Widget Function(BuildContext context, bool lit) builder;
  final bool Function(RippleEvent event)? matches;

  @override
  ConsumerState<RipplePulse> createState() => _RipplePulseState();
}

class _RipplePulseState extends ConsumerState<RipplePulse> {
  Timer? _timer;
  bool _lit = false;

  @override
  void initState() {
    super.initState();
    // A row for a new entry is built after the event arrived, so it asks for
    // an event still fresh.
    final last = ref.read(moneyRippleProvider).value;
    if (last != null &&
        ref.read(clockSourceProvider)().difference(last.at) <
            FincyDurations.rippleHold) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onEvent(last);
      });
    }
  }

  void _onEvent(RippleEvent event) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    if (!(widget.matches?.call(event) ?? true)) return;
    _timer?.cancel();
    _timer = Timer(FincyDurations.rippleStep * widget.step, () {
      setState(() => _lit = true);
      _timer = Timer(FincyDurations.rippleHold, () {
        setState(() => _lit = false);
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(moneyRippleProvider, (_, next) {
      final event = next.value;
      if (event != null) _onEvent(event);
    });
    return widget.builder(context, _lit);
  }
}
