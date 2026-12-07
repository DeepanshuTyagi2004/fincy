import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/rings_tokens.dart';

/// A chip placed on one ring at [angle] degrees (0 = top, clockwise).
/// [ring] 1 is the innermost; null means the outermost.
class RingSatellite {
  const RingSatellite({required this.angle, this.ring, required this.child});

  final double angle;
  final int? ring;
  final Widget child;
}

/// Dashed concentric rings that turn slowly, one travelling teal node on each
/// (prototype `rings()`). Odd rings turn forward, even rings back. Under
/// reduced motion the rings hold still and no ticker runs.
class Rings extends StatefulWidget {
  const Rings({
    super.key,
    required this.size,
    this.ringCount = RingTokens.maxCount,
    this.center,
    this.satellites = const [],
    this.animate = true,
  }) : assert(
         ringCount == RingTokens.minCount || ringCount == RingTokens.maxCount,
       );

  final double size;
  final int ringCount;
  final Widget? center;
  final List<RingSatellite> satellites;

  /// False holds the rings still, as reduced motion does (the app's ambient
  /// motion switch, which tests turn off so screens can settle).
  final bool animate;

  @override
  State<Rings> createState() => _RingsState();
}

class _RingsState extends State<Rings> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: RingTokens.cycle,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Rings old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (!widget.animate || MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _diameter(int ring) =>
      widget.size *
      (RingTokens.base + RingTokens.step * ring / widget.ringCount);

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final box = Size.square(widget.size);
    final centre = box.center(Offset.zero);
    return SizedBox.fromSize(
      size: box,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: box,
                painter: _RingsPainter(
                  diameters: [
                    for (var k = 1; k <= widget.ringCount; k++) _diameter(k),
                  ],
                  turns: _controller,
                  line: colors.rgLine,
                  node: colors.accent,
                ),
              ),
            ),
          ),
          if (widget.center != null) widget.center!,
          for (final sat in widget.satellites)
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _AtPoint(
                  centre +
                      _polar(
                        _diameter(
                              (sat.ring ?? widget.ringCount).clamp(
                                1,
                                widget.ringCount,
                              ),
                            ) *
                            RingTokens.half,
                        sat.angle,
                      ),
                ),
                child: sat.child,
              ),
            ),
        ],
      ),
    );
  }
}

Offset _polar(double radius, double degrees) {
  final a = degrees * math.pi / (RingTokens.fullTurnDegrees * RingTokens.half);
  return Offset(math.sin(a), -math.cos(a)) * radius;
}

/// Places the child's centre on [point].
class _AtPoint extends SingleChildLayoutDelegate {
  const _AtPoint(this.point);

  final Offset point;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) =>
      point - childSize.center(Offset.zero);

  @override
  bool shouldRelayout(_AtPoint old) => old.point != point;
}

class _RingsPainter extends CustomPainter {
  _RingsPainter({
    required this.diameters,
    required this.turns,
    required this.line,
    required this.node,
  }) : super(repaint: turns);

  final List<double> diameters;
  final Animation<double> turns;
  final Color line;
  final Color node;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = RingTokens.lineWidth
      ..color = line;
    final glow = Paint()
      ..color = node.withValues(alpha: RingTokens.nodeGlowAlpha)
      ..maskFilter = const MaskFilter.blur(
        BlurStyle.normal,
        RingTokens.nodeGlowSigma,
      );
    final dot = Paint()..color = node;
    for (var i = 0; i < diameters.length; i++) {
      final k = i + 1;
      final r = diameters[i] * RingTokens.half;
      final forward = k.isOdd;
      final turn =
          turns.value *
          (forward ? RingTokens.forwardTurns : -RingTokens.reverseTurns);
      final start = k > 1
          ? k * RingTokens.nodeStartDegrees / RingTokens.fullTurnDegrees
          : 0.0;
      final angle = 2 * math.pi * (turn + start) - math.pi / 2;
      final dash = (RingTokens.dash + RingTokens.gap) / r;
      final count = (2 * math.pi / dash).round();
      final sweep =
          2 *
          math.pi /
          count *
          RingTokens.dash /
          (RingTokens.dash + RingTokens.gap);
      final rect = Rect.fromCircle(center: centre, radius: r);
      for (var d = 0; d < count; d++) {
        canvas.drawArc(
          rect,
          angle + d * 2 * math.pi / count,
          sweep,
          false,
          stroke,
        );
      }
      final at = centre + Offset(math.cos(angle), math.sin(angle)) * r;
      canvas.drawCircle(at, RingTokens.nodeRadius, glow);
      canvas.drawCircle(at, RingTokens.nodeRadius, dot);
    }
  }

  @override
  bool shouldRepaint(_RingsPainter old) =>
      old.diameters.length != diameters.length ||
      old.diameters.first != diameters.first ||
      old.line != line ||
      old.node != node;
}
