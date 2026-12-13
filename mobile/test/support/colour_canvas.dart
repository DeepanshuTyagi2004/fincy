import 'dart:ui';

/// [Paint.color] rounds to 8 bits per channel, so compare colours by this.
int argb(Color c) => c.toARGB32();

/// A canvas that records circles, arcs, lines and paths with the paint colour
/// they had at call time (painters reuse one [Paint], so the object alone is
/// not enough).
class ColourCanvas implements Canvas {
  final circles = <({Offset at, double radius, Color colour})>[];
  final arcs = <({Rect rect, Color colour, double width})>[];
  final lines = <({Offset from, Offset to, Color colour})>[];
  final paths = <({Path path, PaintingStyle style, Color colour})>[];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) =>
      lines.add((from: p1, to: p2, colour: paint.color));

  @override
  void drawPath(Path path, Paint paint) =>
      paths.add((path: path, style: paint.style, colour: paint.color));

  @override
  void drawCircle(Offset c, double radius, Paint paint) =>
      circles.add((at: c, radius: radius, colour: paint.color));

  @override
  void drawArc(
    Rect rect,
    double startAngle,
    double sweepAngle,
    bool useCenter,
    Paint paint,
  ) => arcs.add((rect: rect, colour: paint.color, width: paint.strokeWidth));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
