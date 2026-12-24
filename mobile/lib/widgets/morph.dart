import 'package:flutter/material.dart';

import '../app/theme/fincy_motion.dart';

/// Content that changes shape: give [child] a key per state. A new key fades
/// over the old content while the box glides to the new height, so nothing
/// jumps in one frame; the same key only follows a new height. What leaves
/// takes no touches or focus and is hidden from screen readers. Under reduced
/// motion it changes at once. For a section that comes and goes, `Reveal`.
///
/// `Morph(child: KeyedSubtree(key: ValueKey(step), child: body))`
class Morph extends StatelessWidget {
  const Morph({super.key, this.fill = false, required this.child});

  /// For a body as big as the room it has (a page's loading, error and list,
  /// anything with an `Expanded` or a scroll view): contents only fade over
  /// each other, as there is no height to follow.
  final bool fill;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final switcher = AnimatedSwitcher(
      duration: FincyDurations.m,
      reverseDuration: FincyDurations.s,
      switchInCurve: const Interval(
        FincyMotion.morphHandover,
        1,
        curve: FincyCurves.standard,
      ),
      switchOutCurve: const Interval(FincyMotion.morphHandover, 1),
      layoutBuilder: (current, previous) => Stack(
        fit: fill ? StackFit.expand : StackFit.loose,
        children: [
          for (final old in previous)
            // Out of the layout, so the height is the new content's alone.
            Positioned(
              key: old.key,
              top: 0,
              left: 0,
              right: 0,
              bottom: fill ? 0 : null,
              child: IgnorePointer(
                child: ExcludeSemantics(child: ExcludeFocus(child: old)),
              ),
            ),
          ?current,
        ],
      ),
      child: child,
    );
    return fill ? switcher : MorphSize(child: switcher);
  }
}

/// A box that glides to its [child]'s height when that changes. At once under
/// reduced motion.
class MorphSize extends StatelessWidget {
  const MorphSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: FincyDurations.m,
          curve: FincyCurves.emphasized,
          alignment: Alignment.topCenter,
          child: child,
        );
}
