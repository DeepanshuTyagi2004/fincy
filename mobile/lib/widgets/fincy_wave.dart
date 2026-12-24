import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/frame_tokens.dart';

/// The loading wave: a short row of bars that rise and fall. It holds still
/// under reduced motion or with [animate] off. Decoration only: the words
/// beside it say what is being waited for.
class FincyWave extends StatefulWidget {
  const FincyWave({
    super.key,
    this.height = FrameTokens.waveHeight,
    this.bars = FrameTokens.waveBars,
    this.color,
    this.animate = true,
  });

  final double height;
  final int bars;

  /// The ink when null.
  final Color? color;
  final bool animate;

  @override
  State<FincyWave> createState() => _FincyWaveState();
}

class _FincyWaveState extends State<FincyWave>
    with SingleTickerProviderStateMixin {
  late final _cycle = AnimationController(
    vsync: this,
    duration: FrameTokens.wavePeriod,
  );

  @override
  void dispose() {
    _cycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moving = widget.animate && !MediaQuery.disableAnimationsOf(context);
    if (moving && !_cycle.isAnimating) {
      _cycle.repeat();
    } else if (!moving && _cycle.isAnimating) {
      _cycle.stop();
    }
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(
            widget.bars * (FrameTokens.waveBarWidth + FrameTokens.waveGap) -
                FrameTokens.waveGap,
            widget.height,
          ),
          painter: WavePainter(
            color: widget.color ?? context.fincyColors.text,
            cycle: _cycle,
            moving: moving,
          ),
        ),
      ),
    );
  }
}

/// Bars spread evenly from the left edge, as many as fit the width.
class WavePainter extends CustomPainter {
  WavePainter({required this.color, required this.cycle, required this.moving})
    : super(repaint: cycle);

  final Color color;
  final Animation<double> cycle;
  final bool moving;

  /// The share of the full height bar [i] has at [t] of one cycle.
  static double share(int i, double t) {
    final offset =
        (i * FrameTokens.waveScatter % FrameTokens.waveSteps) /
        FrameTokens.waveSteps;
    final swing = (1 - math.cos((t + offset) * math.pi * 2)) / 2;
    return FrameTokens.waveLow + (1 - FrameTokens.waveLow) * swing;
  }

  @override
  void paint(Canvas canvas, Size size) {
    const step = FrameTokens.waveBarWidth + FrameTokens.waveGap;
    final paint = Paint()..color = color;
    for (var i = 0; i * step + FrameTokens.waveBarWidth <= size.width; i++) {
      final h =
          size.height *
          (moving ? share(i, cycle.value) : FrameTokens.waveStill);
      canvas.drawRect(
        Rect.fromLTWH(
          i * step,
          (size.height - h) / 2,
          FrameTokens.waveBarWidth,
          h,
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.color != color || old.moving != moving || old.cycle != cycle;
}
