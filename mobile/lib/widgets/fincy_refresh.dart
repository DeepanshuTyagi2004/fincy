import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/refresh_tokens.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';

/// Two-stage pull to refresh (#123, #124). Pulling the page down at the top
/// moves the whole [child] down and opens a space above it with a glowing wave
/// line and one line of text. Letting go past the first stage calls
/// [onRefresh]; past the second it calls [onHardRefresh] (or [onRefresh] when
/// there is none). The page springs straight back up at once: the read has its
/// own progress glow, so nothing rests or spins here.
///
/// [child] must scroll even when its content is short
/// (`AlwaysScrollableScrollPhysics`), or nothing can be pulled. Overscroll is
/// read from the child's scroll notifications: the overscroll amount on
/// clamping physics (Android, which this widget makes the default for its
/// child) and negative pixels on bouncing physics.
class FincyRefresh extends StatefulWidget {
  const FincyRefresh({
    super.key,
    required this.onRefresh,
    this.onHardRefresh,
    required this.child,
  });

  final RefreshCallback onRefresh;
  final RefreshCallback? onHardRefresh;
  final Widget child;

  @override
  State<FincyRefresh> createState() => _FincyRefreshState();
}

/// What the text above the wave says: nothing, "pull more", or "release".
enum _Hint { none, pullMore, release }

class _FincyRefreshState extends State<FincyRefresh>
    with TickerProviderStateMixin {
  final _offset = ValueNotifier<double>(0);
  late final _flow = AnimationController(
    vsync: this,
    duration: RefreshTokens.flow,
  );
  late final _back = AnimationController(
    vsync: this,
    duration: RefreshTokens.back,
  )..addListener(_springBack);

  double _raw = 0;
  double _from = 0;
  bool _dragging = false;
  bool _busy = false;
  bool _ticked = false;

  /// The last touch was cancelled by the system (not lifted): it refreshes
  /// nothing, however far it pulled.
  bool _cancelled = false;
  _Hint _hint = _Hint.none;
  Curve _curve = FincyCurves.spring;

  @override
  void dispose() {
    _flow.dispose();
    _back.dispose();
    _offset.dispose();
    super.dispose();
  }

  bool get _hasHard => widget.onHardRefresh != null;

  void _springBack() =>
      _offset.value = _from * (1 - _curve.transform(_back.value));

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification) {
      if (n.dragDetails != null) _begin();
    } else if (!_dragging) {
      return false;
    } else if (n is OverscrollNotification) {
      // Down at the top grows the pull; back up shrinks it, also when the
      // content is too short to scroll.
      if (n.dragDetails != null && (n.overscroll < 0 || _raw > 0)) {
        _setRaw(_raw - n.overscroll);
      }
    } else if (n is ScrollUpdateNotification) {
      if (n.dragDetails == null) {
        _release();
      } else if (n.metrics.pixels < n.metrics.minScrollExtent) {
        _setRaw(n.metrics.minScrollExtent - n.metrics.pixels);
      } else if (_raw > 0) {
        _setRaw(_raw - (n.scrollDelta ?? 0));
      }
    } else if (n is ScrollEndNotification) {
      _release();
    }
    return false;
  }

  void _begin() {
    // Single flight: no new pull while the last callback is still running.
    _dragging = !_busy;
    if (!_dragging) return;
    _back.stop();
    _raw = _offset.value;
  }

  void _setRaw(double raw) {
    _raw = math.max(0, raw);
    final s2 = RefreshTokens.stage2;
    final d = math.min(
      RefreshTokens.maxPull,
      _raw < s2 ? _raw : s2 + (_raw - s2) * RefreshTokens.resistance,
    );
    _offset.value = d;
    if (_raw > 0 && !_flow.isAnimating && !_reduced) {
      unawaited(_flow.repeat());
    }
    _crossings(d);
  }

  bool get _reduced => MediaQuery.disableAnimationsOf(context);

  void _crossings(double d) {
    final hard = d >= RefreshTokens.stage2;
    if (hard && !_ticked && _hasHard) unawaited(HapticFeedback.lightImpact());
    _ticked = hard;
    if (!_hasHard) return;
    final hint = hard
        ? _Hint.release
        : d >= RefreshTokens.textFadeStart
        ? _Hint.pullMore
        : _Hint.none;
    if (hint == _hint) return;
    _hint = hint;
    if (hint == _Hint.none) return;
    final l10n = AppLocalizations.of(context);
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        hint == _Hint.release ? l10n.refreshReleaseHard : l10n.refreshPullMore,
        Directionality.of(context),
      ),
    );
  }

  void _release() {
    if (!_dragging) return;
    _dragging = false;
    _ticked = false;
    _hint = _Hint.none;
    _flow.stop();
    final d = _offset.value;
    _from = d;
    _curve = _reduced ? FincyCurves.standard : FincyCurves.spring;
    _back.forward(from: 0);
    if (_cancelled || d < RefreshTokens.stage1) return;
    final hard = d >= RefreshTokens.stage2 ? widget.onHardRefresh : null;
    _busy = true;
    unawaited(
      Future.sync(hard ?? widget.onRefresh).whenComplete(() => _busy = false),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(
        context,
      ).copyWith(physics: const ClampingScrollPhysics(), overscroll: false),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: Listener(
          onPointerDown: (_) => _cancelled = false,
          onPointerCancel: (_) => _cancelled = true,
          child: Stack(
            children: [
              ValueListenableBuilder<double>(
                valueListenable: _offset,
                // Its own layer: a pull moves the page, never repaints it.
                child: RepaintBoundary(child: widget.child),
                builder: (context, d, child) =>
                    Transform.translate(offset: Offset(0, d), child: child),
              ),
              // On top of the page so art that runs above the page's own top
              // edge (Home's hero under the status bar) never shows in the gap.
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_offset, _flow]),
                  builder: (context, _) => _space(context, _offset.value),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The space the pull opens above the page: an opaque band in the page
  /// background, the text just above the wave, and the wave along its bottom
  /// edge.
  Widget _space(BuildContext context, double d) {
    if (d <= 0) return const SizedBox.shrink();
    final colors = context.fincyColors;
    final hard = d >= RefreshTokens.stage2;
    final pull = math.min(1.0, d / RefreshTokens.stage2);
    final amp = math.min(
      RefreshTokens.ampBase +
          pull *
              (hard ? RefreshTokens.ampGrowHard : RefreshTokens.ampGrowQuick),
      math.max(0.0, (d - RefreshTokens.ampInset) * RefreshTokens.ampShare),
    );
    final l10n = AppLocalizations.of(context);
    final textFade =
        ((d - RefreshTokens.textFadeStart) / RefreshTokens.textFadeSpan).clamp(
          0.0,
          1.0,
        );
    final text = Theme.of(context).textTheme.bodyMedium;
    return SizedBox(
      height: d,
      child: ClipRect(
        child: ColoredBox(
          color: colors.bg,
          child: Stack(
            children: [
              if (_hasHard)
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      bottom:
                          RefreshTokens.waveBaseline + RefreshTokens.textGap,
                      left: Space.s16,
                      right: Space.s16,
                    ),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: ExcludeSemantics(
                        child: Opacity(
                          opacity: textFade,
                          child: Text(
                            hard
                                ? l10n.refreshReleaseHard
                                : l10n.refreshPullMore,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: text?.copyWith(
                              color: hard ? colors.accent : colors.text2,
                              fontWeight: hard ? FontWeight.w600 : null,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: RefreshTokens.waveBox,
                child: CustomPaint(
                  painter: RefreshWavePainter(
                    color: colors.accent,
                    amplitude: amp,
                    waves: hard
                        ? RefreshTokens.wavesHard
                        : RefreshTokens.wavesQuick,
                    phase: _flow.value * math.pi * 2,
                    visibility: math.min(1.0, d / RefreshTokens.lineFadeIn),
                    hard: hard,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The accent wave line with a blurred glow underneath, drawn across the full
/// width. [visibility] (0 to 1) fades both in as the page opens.
class RefreshWavePainter extends CustomPainter {
  const RefreshWavePainter({
    required this.color,
    required this.amplitude,
    required this.waves,
    required this.phase,
    required this.visibility,
    required this.hard,
  });

  final Color color;
  final double amplitude;
  final double waves;
  final double phase;
  final double visibility;
  final bool hard;

  @override
  void paint(Canvas canvas, Size size) {
    final base = size.height - RefreshTokens.waveBaseline;
    final path = Path();
    for (var x = 0.0; x <= size.width; x += RefreshTokens.waveStep) {
      final y =
          base +
          amplitude * math.sin(x / size.width * math.pi * 2 * waves + phase);
      x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    final glowAlpha = hard
        ? RefreshTokens.glowAlphaHard
        : RefreshTokens.glowAlphaQuick;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = hard
            ? RefreshTokens.glowWidthHard
            : RefreshTokens.glowWidthQuick
        ..color = color.withValues(alpha: glowAlpha * visibility)
        ..maskFilter = const MaskFilter.blur(
          BlurStyle.normal,
          RefreshTokens.glowSigma,
        ),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = RefreshTokens.lineWidth
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: visibility),
    );
  }

  @override
  bool shouldRepaint(RefreshWavePainter old) =>
      old.color != color ||
      old.amplitude != amplitude ||
      old.waves != waves ||
      old.phase != phase ||
      old.visibility != visibility ||
      old.hard != hard;
}
