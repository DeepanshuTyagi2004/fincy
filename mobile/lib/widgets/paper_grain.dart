import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/theme/silk_tokens.dart';

/// Laid-paper grain over [child] on the light theme; nothing on the dark one.
/// It takes no touches and says nothing to a screen reader.
class PaperGrain extends StatelessWidget {
  const PaperGrain({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomPaint(
    foregroundPainter: Theme.of(context).brightness == Brightness.light
        ? const PaperGrainPainter()
        : null,
    child: child,
  );
}

/// Tiles one small noise picture, drawn once.
class PaperGrainPainter extends CustomPainter {
  const PaperGrainPainter();

  static final Paint _paint = Paint()
    ..shader = ui.ImageShader(
      _tile(),
      TileMode.repeated,
      TileMode.repeated,
      Matrix4.identity().storage,
    );

  static ui.Image _tile() {
    final random = math.Random(GrainTokens.seed);
    final dots = List.generate(GrainTokens.levels, (_) => <Offset>[]);
    for (var y = 0; y < GrainTokens.tile; y++) {
      for (var x = 0; x < GrainTokens.tile; x++) {
        dots[random.nextInt(GrainTokens.levels)].add(
          Offset(x.toDouble(), y.toDouble()),
        );
      }
    }
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (var level = 1; level < GrainTokens.levels; level++) {
      canvas.drawPoints(
        ui.PointMode.points,
        dots[level],
        Paint()
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.square
          ..color = const Color(GrainTokens.colour).withValues(
            alpha: GrainTokens.maxAlpha * level / (GrainTokens.levels - 1),
          ),
      );
    }
    return recorder.endRecording().toImageSync(
      GrainTokens.tile,
      GrainTokens.tile,
    );
  }

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, _paint);

  @override
  bool shouldRepaint(PaperGrainPainter old) => false;
}
