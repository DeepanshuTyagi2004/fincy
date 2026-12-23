import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/read_glow_tokens.dart';
import 'fincy_wave.dart';

/// The read progress (#115): a small wave along the top edge of the app while
/// messages are read. A [progress] from 0 to 1 fills the bars up to that
/// point; null moves them all. With reduced motion, or [animate] off, the wave
/// holds still.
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
            height: FrameTokens.readWaveHeight,
            width: double.infinity,
            child: CustomPaint(
              painter: _ReadWavePainter(
                color: context.fincyColors.text,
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

/// A row of small bars across the top: moving while the read goes, still under
/// reduced motion, and filled up to [progress] when it is known.
class _ReadWavePainter extends CustomPainter {
  _ReadWavePainter({required this.color, required this.progress, this.sweep})
    : super(repaint: sweep);

  final Color color;
  final double? progress;
  final Animation<double>? sweep;

  @override
  void paint(Canvas canvas, Size size) {
    const step = FrameTokens.waveBarWidth + FrameTokens.waveGap;
    final done = (progress ?? 1).clamp(0.0, 1.0) * size.width;
    final full = Paint()..color = color;
    final faint = Paint()
      ..color = color.withValues(alpha: FrameTokens.readTrackAlpha);
    final sweep = this.sweep;
    var i = 0;
    for (var x = 0.0; x < size.width; x += step, i++) {
      final h =
          size.height *
          (sweep == null
              ? FrameTokens.waveStill
              : WavePainter.share(i, sweep.value));
      canvas.drawRect(
        Rect.fromLTWH(
          x,
          (size.height - h) / 2,
          FrameTokens.waveBarWidth,
          h,
        ),
        x < done ? full : faint,
      );
    }
  }

  @override
  bool shouldRepaint(_ReadWavePainter old) =>
      old.color != color || old.progress != progress || old.sweep != sweep;
}
