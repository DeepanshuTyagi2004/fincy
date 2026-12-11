import 'package:flutter/widgets.dart';
import 'package:flutter/physics.dart';

import '../app/theme/fincy_motion.dart';

final _spring = SpringDescription.withDampingRatio(
  mass: 1,
  stiffness: FincySprings.sizeStiffness,
  ratio: FincySprings.sizeDamping,
);

/// Springs [c] (an unbounded controller) to [to] on the size spring
/// ([FincySprings]), from where it is and at the speed it has, so a new
/// target mid-move never kinks or restarts. A settled spring is within
/// [tolerance] of [to], not on it: the last bit snaps, then [onDone] runs.
/// A newer target cancels this one, which then never completes. Under
/// reduced motion ([context]) [c] jumps to [to] and [onDone] runs at once.
void springTo(
  BuildContext context,
  AnimationController c,
  double to,
  Tolerance tolerance, {
  VoidCallback? onDone,
}) {
  if (MediaQuery.disableAnimationsOf(context)) {
    c.value = to;
    onDone?.call();
    return;
  }
  final sim = SpringSimulation(
    _spring,
    c.value,
    to,
    c.velocity,
    tolerance: tolerance,
  );
  c.animateWith(sim).then((_) {
    c.value = to;
    onDone?.call();
  });
}
