import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/read_glow_tokens.dart';

/// The progress glow (#115): a thin accent line with a soft glow along the top
/// edge of the app while messages are read. A [progress] from 0 to 1 draws a
/// determinate line; null sweeps a shimmer across. With reduced motion, or
/// [animate] off, the shimmer is one static line.
///
/// It appears only when a read lasts [ReadGlowTokens.showDelay], and then
/// says [label] once, politely, to a screen reader.
class ReadGlow extends StatefulWidget {
  const ReadGlow({
    super.key,
    required this.visible,
    required this.label,
    this.progress,
    this.animate = true,
  });

  final bool visible;
  final String label;
  final double? progress;
  final bool animate;

  @override
  State<ReadGlow> createState() => _ReadGlowState();
}

class _ReadGlowState extends State<ReadGlow>
    with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(
    vsync: this,
    duration: ReadGlowTokens.sweep,
  );
  Timer? _delay;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (widget.visible) _scheduleShow();
  }

  @override
  void didUpdateWidget(ReadGlow old) {
    super.didUpdateWidget(old);
    if (widget.visible == old.visible) return;
    _delay?.cancel();
    if (widget.visible) {
      _scheduleShow();
    } else {
      setState(() => _shown = false);
    }
  }

  void _scheduleShow() {
    _delay = Timer(ReadGlowTokens.showDelay, () {
      if (!mounted) return;
      setState(() => _shown = true);
      unawaited(
        SemanticsService.sendAnnouncement(
          View.of(context),
          widget.label,
          Directionality.of(context),
        ),
      );
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sweeping =
        _shown &&
        widget.animate &&
        widget.progress == null &&
        !MediaQuery.disableAnimationsOf(context);
    if (sweeping && !_sweep.isAnimating) {
      unawaited(_sweep.repeat());
    } else if (!sweeping && _sweep.isAnimating) {
      _sweep.stop();
    }
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: _shown ? 1 : 0,
        duration: ReadGlowTokens.fade,
        child: Semantics(
          container: true,
          label: _shown ? widget.label : null,
          child: SizedBox(
            key: const ValueKey('read-glow'),
            height: ReadGlowTokens.height,
            width: double.infinity,
            child: CustomPaint(
              painter: _GlowPainter(
                accent: context.fincyColors.accent,
                progress: widget.progress,
                sweep: sweeping ? _sweep : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The line, each part with a blurred glow under it: the determinate part
/// over a faint track, the moving shimmer over that track, or (no progress
/// and no sweep) one static line.
class _GlowPainter extends CustomPainter {
  _GlowPainter({required this.accent, required this.progress, this.sweep})
    : super(repaint: sweep);

  final Color accent;
  final double? progress;
  final Animation<double>? sweep;

  @override
  void paint(Canvas canvas, Size size) {
    final whole = Offset.zero & size;
    final sweep = this.sweep;
    final progress = this.progress;
    if (progress == null && sweep == null) {
      _line(canvas, whole, null);
      return;
    }
    canvas.drawRect(
      whole,
      Paint()..color = accent.withValues(alpha: ReadGlowTokens.trackAlpha),
    );
    if (progress != null) {
      _line(
        canvas,
        Offset.zero & Size(size.width * progress.clamp(0, 1), size.height),
        null,
      );
      return;
    }
    final share = size.width * ReadGlowTokens.shimmerShare;
    final lit = Rect.fromLTWH(
      (size.width + share) * sweep!.value - share,
      0,
      share,
      size.height,
    );
    final fade = accent.withValues(alpha: 0);
    _line(
      canvas,
      lit,
      LinearGradient(colors: [fade, accent, fade]).createShader(lit),
    );
  }

  void _line(Canvas canvas, Rect rect, Shader? shader) => canvas
    ..drawRect(
      rect,
      Paint()
        ..color = accent.withValues(alpha: ReadGlowTokens.glowAlpha)
        ..shader = shader
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          ReadGlowTokens.glowSigma,
        ),
    )
    ..drawRect(
      rect,
      Paint()
        ..color = accent
        ..shader = shader,
    );

  @override
  bool shouldRepaint(_GlowPainter old) =>
      old.accent != accent || old.progress != progress || old.sweep != sweep;
}
