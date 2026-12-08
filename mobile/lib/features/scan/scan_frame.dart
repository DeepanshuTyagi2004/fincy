import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/scan_tokens.dart';
import '../../app/theme/tokens.dart';

/// A small translucent control floating over the camera: dark glass with a
/// light blur and a hairline ring, nothing that would hide the picture. It is
/// the same on a light or dark theme, since the picture under it is the same.
class ScanGlass extends StatelessWidget {
  const ScanGlass({
    super.key,
    required this.child,
    this.radius = Radii.pill,
    this.selected = false,
    this.themed = false,
  });

  final Widget child;
  final double radius;

  /// Takes the theme's colours instead of white on dark: for a card that
  /// holds text on the plain screen, with no picture behind it.
  final bool themed;

  /// The control is on (the lit torch): a teal ring.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final shape = BorderRadius.circular(radius);
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: ScanLook.glassBlur,
          sigmaY: ScanLook.glassBlur,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: themed
                ? colors.bg.withValues(alpha: ScanLook.cardAlpha)
                : ScanLook.glass,
            border: Border.all(
              color: selected
                  ? colors.accent
                  : themed
                  ? colors.glassLine
                  : ScanLook.glassRing,
            ),
          ),
          child: themed
              ? child
              : IconTheme(
                  data: const IconThemeData(color: ScanLook.onGlass),
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(color: ScanLook.onGlass),
                    child: child,
                  ),
                ),
        ),
      ),
    );
  }
}

/// What the camera shows while it runs: a dimmed scrim round a rounded square
/// to aim at, corner brackets and a slow, soft pulse. It is only an aim: the
/// whole picture is scanned. Still under reduced motion.
class ScanFrame extends ConsumerStatefulWidget {
  const ScanFrame({super.key});

  /// The frame's side, as a share of the shorter side of the screen.
  static const share = ScanLook.frameShare;

  /// One breath, in and out.
  static const pulse = ScanLook.pulse;

  /// The frame's rectangle on a screen of [size].
  static Rect rectFor(Size size) => Rect.fromCenter(
    center: size.center(Offset.zero),
    width: size.shortestSide * share,
    height: size.shortestSide * share,
  );

  @override
  ConsumerState<ScanFrame> createState() => _ScanFrameState();
}

class _ScanFrameState extends ConsumerState<ScanFrame>
    with SingleTickerProviderStateMixin {
  // A full pulse is 1.6 s: 0.8 s each way.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ScanFrame.pulse ~/ 2,
  );
  late final Animation<double> _breath = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOut,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final animate =
        ref.watch(ambientMotionProvider) &&
        !MediaQuery.disableAnimationsOf(context);
    if (animate && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!animate && _controller.isAnimating) {
      _controller.stop();
    }
    final accent = context.fincyColors.accent;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, box) {
          final rect = ScanFrame.rectFor(box.biggest);
          return AnimatedBuilder(
            animation: _breath,
            builder: (context, _) => CustomPaint(
              key: const ValueKey('scan-frame'),
              size: box.biggest,
              painter: _FramePainter(
                rect: rect,
                accent: accent,
                breath: _breath.value,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter({
    required this.rect,
    required this.accent,
    required this.breath,
  });

  final Rect rect;
  final Color accent;

  /// 0 to 1: how far into the pulse.
  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    // The pulse grows the frame by up to 2% and brightens its glow.
    final box = Rect.fromCenter(
      center: rect.center,
      width: rect.width * (1 + ScanLook.pulseGrow * breath),
      height: rect.height * (1 + ScanLook.pulseGrow * breath),
    );
    final hole = RRect.fromRectAndRadius(
      box,
      const Radius.circular(ScanLook.frameRadius),
    );
    final scrim = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(hole),
    );
    canvas.drawPath(scrim, Paint()..color = ScanLook.scrim);

    canvas.drawRRect(
      hole,
      Paint()
        ..color = accent.withValues(
          alpha: ScanLook.glowRest + ScanLook.glowPulse * breath,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = ScanLook.glowStroke
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          ScanLook.glowBlur,
        ),
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..color = ScanLook.hairline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final stroke = Paint()
      ..color = accent.withValues(
        alpha: ScanLook.bracketRest + ScanLook.bracketPulse * breath,
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = ScanLook.bracketStroke
      ..strokeCap = StrokeCap.round;
    for (final (corner, dx, dy) in [
      (box.topLeft, 1.0, 1.0),
      (box.topRight, -1.0, 1.0),
      (box.bottomRight, -1.0, -1.0),
      (box.bottomLeft, 1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(corner.dx + dx * ScanLook.bracketArm, corner.dy)
          ..lineTo(corner.dx + dx * ScanLook.frameRadius, corner.dy)
          ..quadraticBezierTo(
            corner.dx,
            corner.dy,
            corner.dx,
            corner.dy + dy * ScanLook.frameRadius,
          )
          ..lineTo(corner.dx, corner.dy + dy * ScanLook.bracketArm),
        stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_FramePainter old) =>
      old.rect != rect || old.accent != accent || old.breath != breath;
}
