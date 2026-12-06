import 'package:flutter/material.dart';

import '../../app/theme/fincy_motion.dart';

const Duration _out = FincyDurations.tabOut;
const Duration _in = FincyDurations.tabIn;
const double _outScale = FincyMotion.tabOutScale;
const double _inScale = FincyMotion.tabInScale;

/// The tab container: keeps every visited tab alive and cross-fades between
/// them with the fade-through of MOTION.md §3. The old tab fades out and
/// shrinks to 0.985 over 90 ms (accelerate), then the new one fades in from
/// 1.015 over 240 ms (emphasized). Under reduced motion the tab swaps at once.
class FadeThroughBranches extends StatefulWidget {
  const FadeThroughBranches({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  State<FadeThroughBranches> createState() => _FadeThroughBranchesState();
}

class _FadeThroughBranchesState extends State<FadeThroughBranches>
    with SingleTickerProviderStateMixin {
  static final double _outShare =
      _out.inMilliseconds / (_out + _in).inMilliseconds;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _out + _in,
    value: 1,
  );
  late int _from = widget.index;

  @override
  void didUpdateWidget(FadeThroughBranches old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    _from = old.index;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _controller,
    builder: (context, _) {
      final v = _controller.value;
      final fadingOut = v < _outShare;
      final shown = fadingOut ? _from : widget.index;
      final double opacity;
      final double scale;
      if (fadingOut) {
        final t = FincyCurves.accelerate.transform(v / _outShare);
        opacity = 1 - t;
        scale = 1 - (1 - _outScale) * t;
      } else {
        final t = FincyCurves.emphasized.transform(
          (v - _outShare) / (1 - _outShare),
        );
        opacity = t;
        scale = _inScale + (1 - _inScale) * t;
      }
      return Stack(
        fit: StackFit.expand,
        children: [
          for (var i = 0; i < widget.children.length; i++)
            Offstage(
              offstage: i != shown,
              child: TickerMode(
                enabled: i == shown,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: scale,
                    child: widget.children[i],
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}
