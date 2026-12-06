import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../app/theme/orb_tokens.dart';

/// Loads the orb fragment program. Replaced in tests to simulate a shader that
/// fails to load.
typedef OrbProgramLoader = Future<ui.FragmentProgram> Function();

/// One shared load of `shaders/orb.frag`; null when it cannot load, in which
/// case orbs draw the static gradient sphere.
abstract final class OrbShader {
  static OrbProgramLoader loader = assetLoader;
  static Future<ui.FragmentProgram?>? _program;

  static Future<ui.FragmentProgram> assetLoader() =>
      ui.FragmentProgram.fromAsset('shaders/orb.frag');

  static Future<ui.FragmentProgram?> program() =>
      _program ??= Future.sync(loader)
          .then<ui.FragmentProgram?>((program) => program)
          .catchError((Object _) => null);

  /// Forgets the cached load (tests swap [loader]).
  @visibleForTesting
  static void reset() => _program = null;
}

/// The hue a [id] gets: `me` is violet, `guest` is pearl, anything else is
/// picked by a stable hash so a person looks the same everywhere.
OrbHue orbHueFor(String id) => switch (id) {
  'me' => OrbTokens.meHue,
  'guest' => OrbTokens.guestHue,
  _ => OrbHue.values[_idHash(id) % OrbHue.values.length],
};

/// The flow seed of [id], 0 to 99.99.
double orbSeedFor(String id) =>
    ((_idHash(id) >>> OrbTokens.seedShift) % OrbTokens.seedRange) /
    OrbTokens.seedDivisor;

/// FNV-1a over the UTF-16 code units, 32 bit.
int _idHash(String id) {
  var h = OrbTokens.hashBasis;
  for (final unit in id.codeUnits) {
    h ^= unit;
    h = (h * OrbTokens.hashPrime) & OrbTokens.hashMask;
  }
  return h;
}

/// What the painter draws this frame.
class OrbFrame extends ChangeNotifier {
  OrbFrame(OrbFlow flow, {required this.seed})
    : speed = flow.speed,
      energy = flow.energy,
      petals = flow.petals;

  final double seed;
  double speed;
  double energy;
  double petals;
  double clock = 0;
  double scale = 1;

  /// Shader time: the flow clock plus a per-seed offset.
  double get time => clock + seed * OrbTokens.seedTimeShift;

  /// The fixed frame used under reduced motion.
  double get stillTime => seed * OrbTokens.stillScale + OrbTokens.stillBase;

  /// Eases toward [target] over about 400 ms and advances the flow by [dt].
  void step(double dt, OrbFlow target) {
    final k = (dt * OrbTokens.easeRate).clamp(0.0, 1.0);
    speed += (target.speed - speed) * k;
    energy += (target.energy - energy) * k;
    petals += (target.petals - petals) * k;
    clock += dt * speed;
    notifyListeners();
  }

  void snapTo(OrbFlow target) {
    speed = target.speed;
    energy = target.energy;
    petals = target.petals;
    scale = 1;
    notifyListeners();
  }
}

/// A living glass orb: a flowing two-tone interior drawn by a fragment shader
/// under a glass skin. Under reduced motion it is one fixed frame and runs no
/// ticker. If the shader cannot load it is a static gradient sphere.
class Orb extends StatefulWidget {
  const Orb({
    super.key,
    required this.id,
    required this.size,
    this.state = OrbState.calm,
    this.label,
    this.hue,
  });

  /// Stable id (a phone number, `me`, `guest`) that picks the hue and seed.
  final String id;
  final double size;
  final OrbState state;

  /// Spoken name. Without it the orb is hidden from screen readers.
  final String? label;

  /// Overrides the hue the id would pick (the user's own choice, `me`).
  final OrbHue? hue;

  @override
  State<Orb> createState() => _OrbState();
}

class _OrbState extends State<Orb> with TickerProviderStateMixin {
  late final OrbFrame _frame = OrbFrame(
    widget.state.flow,
    seed: orbSeedFor(widget.id),
  );
  Ticker? _ticker;
  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;
  Duration _swellEnd = Duration.zero;
  bool _swelling = false;

  @override
  void initState() {
    super.initState();
    OrbShader.program().then((program) {
      if (mounted && program != null) {
        setState(() => _shader = program.fragmentShader());
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _ticker?.dispose();
      _ticker = null;
      _swelling = false;
      _frame.snapTo(widget.state.flow);
    } else {
      if (_ticker == null) {
        // A new ticker counts from zero: drop the old one's bookkeeping.
        _last = Duration.zero;
        _swellEnd = Duration.zero;
        _swelling = false;
        _ticker = createTicker(_tick)..start();
      }
    }
  }

  @override
  void didUpdateWidget(Orb old) {
    super.didUpdateWidget(old);
    if (old.state == widget.state) return;
    if (_ticker == null) {
      _frame.snapTo(widget.state.flow);
    } else {
      _swelling = widget.state.swells;
      _swellEnd = _last + OrbTokens.swell;
    }
  }

  OrbFlow _target() => widget.state.reverts && !_swelling
      ? OrbState.calm.flow
      : widget.state.flow;

  void _tick(Duration elapsed) {
    final dt =
        ((elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond)
            .clamp(0.0, OrbTokens.maxStep);
    _last = elapsed;
    var scale = 1.0;
    if (_swelling) {
      final p =
          1 -
          (_swellEnd - elapsed).inMicroseconds / OrbTokens.swell.inMicroseconds;
      if (p >= 1) {
        _swelling = false;
      } else {
        // One breath: up to the peak at the middle, back down at the end.
        scale = 1 + (OrbTokens.swellScale - 1) * math.sin(p * math.pi);
      }
    }
    _frame.scale = scale;
    _frame.step(dt, _target());
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _shader?.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hue = widget.hue ?? orbHueFor(widget.id);
    final orb = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: OrbPainter(
          frame: _frame,
          hue: hue,
          shader: _shader,
          animated: _ticker != null,
        ),
      ),
    );
    final label = widget.label;
    return label == null
        ? ExcludeSemantics(child: orb)
        : Semantics(
            label: label,
            image: true,
            excludeSemantics: true,
            child: orb,
          );
  }
}

/// Paints the orb: coloured shadow, interior (shader or static sphere), then
/// the glass skin.
class OrbPainter extends CustomPainter {
  OrbPainter({
    required this.frame,
    required this.hue,
    required this.shader,
    required this.animated,
  }) : super(repaint: frame);

  final OrbFrame frame;
  final OrbHue hue;
  final ui.FragmentShader? shader;
  final bool animated;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final center = size.center(Offset.zero);
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..scale(frame.scale)
      ..translate(-center.dx, -center.dy);

    // Coloured shadow, below and a little smaller than the orb.
    canvas.drawCircle(
      center.translate(0, s * OrbTokens.shadowOffset),
      s / 2 - s * OrbTokens.shadowShrink,
      Paint()
        ..color = hue.mid.withValues(alpha: OrbTokens.shadowAlpha)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          s * OrbTokens.shadowBlur,
        ),
    );

    final body = shader;
    if (body == null) {
      canvas.drawCircle(center, s / 2, _spherePaint(rect));
    } else {
      final time = animated ? frame.time : frame.stillTime;
      body
        ..setFloat(0, s)
        ..setFloat(1, s)
        ..setFloat(2, time)
        ..setFloat(3, frame.energy)
        ..setFloat(4, frame.petals)
        ..setFloat(5, frame.seed);
      _setColor(body, 6, hue.hi);
      _setColor(body, 9, hue.mid);
      _setColor(body, 12, hue.lo);
      canvas.drawRect(rect, Paint()..shader = body);
    }
    _skin(canvas, size, center);
    canvas.restore();
  }

  void _setColor(ui.FragmentShader body, int at, Color c) {
    body
      ..setFloat(at, c.r)
      ..setFloat(at + 1, c.g)
      ..setFloat(at + 2, c.b);
  }

  Paint _spherePaint(Rect rect) => Paint()
    ..shader = ui.Gradient.radial(
      rect.center +
          Offset(
            OrbTokens.sphereX * rect.width * OrbTokens.half,
            OrbTokens.sphereY * rect.height * OrbTokens.half,
          ),
      rect.width / 2 * OrbTokens.sphereRadius,
      [hue.hi, hue.mid, hue.lo],
      [0, OrbTokens.sphereMidStop, 1],
    );

  /// Deep pool low, light rim high, white highlight top left, hairline edge.
  void _skin(Canvas canvas, Size size, Offset center) {
    final s = size.width;
    final r = s / 2;
    final clear = OrbTokens.clear;
    final pool = OrbTokens.black.withValues(alpha: OrbTokens.poolAlpha);
    final light = OrbTokens.white.withValues(alpha: OrbTokens.lightAlpha);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          center.translate(0, -s * OrbTokens.poolShift),
          r,
          [clear, clear, pool],
          [0, OrbTokens.poolStart, 1],
        ),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          center.translate(0, s * OrbTokens.lightShift),
          r,
          [clear, clear, light],
          [0, OrbTokens.lightStart, 1],
        ),
    );
    final white = OrbTokens.white;
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          center + Offset(OrbTokens.highlightX * r, OrbTokens.highlightY * r),
          r * OrbTokens.highlightRadius,
          [
            white.withValues(alpha: OrbTokens.highlightAlpha),
            white.withValues(alpha: OrbTokens.highlightMidAlpha),
            clear,
          ],
          [0, OrbTokens.highlightMidStop, 1],
        ),
    );
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = OrbTokens.lineWidth
        ..color = white.withValues(alpha: OrbTokens.lineAlpha),
    );
  }

  @override
  bool shouldRepaint(OrbPainter old) =>
      old.hue != hue || old.shader != shader || old.animated != animated;
}
