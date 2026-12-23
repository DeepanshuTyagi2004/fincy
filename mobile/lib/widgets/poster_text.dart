import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../app/theme/frame_tokens.dart';

/// A large title that never breaks inside a word: text scale stops at
/// [FrameTokens.posterMaxScale], and when the longest word still does not fit
/// the line, the whole title is drawn smaller until it does.
class PosterText extends StatelessWidget {
  const PosterText(this.text, {super.key, required this.style, this.textAlign});

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => _FitWords(
    child: Text(
      text,
      style: style,
      textAlign: textAlign,
      textScaler: MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: FrameTokens.posterMaxScale),
    ),
  );
}

class _FitWords extends SingleChildRenderObjectWidget {
  const _FitWords({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFitWords();
}

/// Lays its text out as wide as the longest word needs and scales it back to
/// the line. Unlike a `LayoutBuilder` it also answers intrinsic sizes, so it
/// may stand in an `IntrinsicHeight` or a filling sliver.
class _RenderFitWords extends RenderProxyBox {
  double _scale = 1;

  double _scaleFor(double maxWidth) {
    final word = child?.getMinIntrinsicWidth(double.infinity) ?? 0;
    return word > maxWidth && word > 0 ? maxWidth / word : 1;
  }

  BoxConstraints _inner(BoxConstraints outer, double scale) => scale == 1
      ? outer
      : BoxConstraints(
          minWidth: outer.minWidth / scale,
          maxWidth: outer.maxWidth / scale,
        );

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMinIntrinsicHeight(double width) =>
      computeMaxIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) {
    final scale = _scaleFor(width);
    return (child?.getMaxIntrinsicHeight(width / scale) ?? 0) * scale;
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final scale = _scaleFor(constraints.maxWidth);
    final inner = child?.getDryLayout(_inner(constraints, scale)) ?? Size.zero;
    return constraints.constrain(inner * scale);
  }

  @override
  void performLayout() {
    _scale = _scaleFor(constraints.maxWidth);
    child!.layout(_inner(constraints, _scale), parentUsesSize: true);
    size = constraints.constrain(child!.size * _scale);
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.scaleByDouble(_scale, _scale, 1, 1);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (_scale == 1) return super.paint(context, offset);
    context.pushTransform(
      needsCompositing,
      offset,
      Matrix4.diagonal3Values(_scale, _scale, 1),
      super.paint,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: Matrix4.diagonal3Values(_scale, _scale, 1),
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  double computeDistanceToActualBaseline(TextBaseline baseline) {
    final below = child?.getDistanceToActualBaseline(baseline);
    return below == null ? size.height : math.min(below * _scale, size.height);
  }
}
