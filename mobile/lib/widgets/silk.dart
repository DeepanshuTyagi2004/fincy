import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/pigments.dart';
import '../app/theme/silk_tokens.dart';

/// How the cloth lies: [plain] is the silk of a page or a tile, the others are
/// the seven flows of a card. The order is the shader's.
enum SilkFlow {
  plain,
  river,
  light,
  molten,
  ribbon,
  strands,
  curtain,
  smoke;

  /// Picks the next flow; tests set a seeded one.
  @visibleForTesting
  static math.Random random = math.Random();
  static SilkFlow _last = plain;

  /// A flow at random, never the one handed out last.
  static SilkFlow next() {
    final rest = [
      for (final flow in values)
        if (flow != plain && flow != _last) flow,
    ];
    return _last = rest[random.nextInt(rest.length)];
  }
}

/// Loads the silk program. Replaced in tests.
typedef SilkProgramLoader = Future<ui.FragmentProgram> Function();

/// One shared load of `shaders/silk.frag`; null when it cannot load, and silk
/// then draws as a plain gradient.
abstract final class SilkShader {
  static SilkProgramLoader loader = assetLoader;
  static Future<ui.FragmentProgram?>? _program;

  static Future<ui.FragmentProgram> assetLoader() =>
      ui.FragmentProgram.fromAsset('shaders/silk.frag');

  static Future<ui.FragmentProgram?> program() =>
      _program ??= Future.sync(loader)
          .then<ui.FragmentProgram?>((program) => program)
          .catchError((Object _) => null);

  /// Forgets the cached load (tests swap [loader]).
  @visibleForTesting
  static void reset() => _program = null;
}

/// Moving silk, behind [child] or filling its parent. With [flowing] it is the
/// silk of a card: one of the seven flows, picked anew each time the card
/// appears or the app comes back to the front, and kept while it is on screen.
/// It holds still under reduced motion, when a sheet, dialog or page covers it
/// and while it is scrolled off screen. Decoration only: screen readers skip it. Clip it to
/// the card's corners from outside.
class Silk extends StatefulWidget {
  const Silk({
    super.key,
    this.pigment = Pigments.plain,
    this.flowing = false,
    this.strength = SilkTokens.flowStrength,
    this.ground,
    this.cover = false,
    this.animate,
    this.child,
  });

  final Pigment pigment;
  final bool flowing;

  /// The most silk a flow lays over [ground], 0 to 1: as strong as the words
  /// over it allow.
  final double strength;

  /// What the silk fades into. Null is the asking card's colour for a flow,
  /// else the page.
  final Color? ground;

  /// A plain silk that covers all of its box instead of fading into [ground].
  final bool cover;

  /// Null follows `ambientMotionProvider` (still with no `ProviderScope`).
  final bool? animate;

  final Widget? child;

  @override
  State<Silk> createState() => _SilkState();
}

class _SilkState extends State<Silk>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final _time = ValueNotifier<double>(SilkTokens.stillTime);
  final List<ScrollPosition> _scrolls = [];
  late final Ticker _ticker = createTicker(_tick);
  ui.FragmentShader? _shader;
  Duration _last = Duration.zero;
  double _from = SilkTokens.stillTime;
  bool _moving = false;
  SilkFlow _flow = SilkFlow.next();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SilkShader.program().then((program) {
      if (mounted && program != null) {
        setState(() => _shader = program.fragmentShader());
      }
    });
  }

  /// A new flow while nobody looks: never a change in front of the user.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.hidden) {
      setState(() => _flow = SilkFlow.next());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _unlisten();
    var scroll = Scrollable.maybeOf(context);
    while (scroll != null) {
      _scrolls.add(scroll.position..addListener(_resume));
      scroll = Scrollable.maybeOf(scroll.context);
    }
    _update();
  }

  @override
  void didUpdateWidget(Silk old) {
    super.didUpdateWidget(old);
    _update();
  }

  bool _ambient() {
    try {
      return ProviderScope.containerOf(
        context,
        listen: false,
      ).read(ambientMotionProvider);
    } on StateError {
      return false;
    }
  }

  void _update() {
    _moving =
        (widget.animate ?? _ambient()) &&
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.isCurrentOf(context) ?? true);
    if (_moving) {
      _resume();
    } else {
      _ticker.stop();
    }
  }

  void _resume() {
    if (!_moving || _ticker.isActive) return;
    _last = Duration.zero;
    _from = _time.value;
    _ticker.start();
  }

  void _tick(Duration elapsed) {
    if (elapsed - _last < SilkTokens.frame) return;
    _last = elapsed;
    // Scrolled away: stop until a scroll brings it back.
    if (!_onScreen()) return _ticker.stop();
    _time.value =
        _from + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
  }

  bool _onScreen() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return true;
    final view = Offset.zero & MediaQuery.sizeOf(context);
    return view.overlaps(box.localToGlobal(Offset.zero) & box.size);
  }

  void _unlisten() {
    for (final position in _scrolls) {
      position.removeListener(_resume);
    }
    _scrolls.clear();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unlisten();
    _ticker.dispose();
    _shader?.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final paint = ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: SilkPainter(
            time: _time,
            shader: _shader,
            pigment: widget.pigment,
            flow: widget.flowing ? _flow : SilkFlow.plain,
            strength: widget.strength,
            ground:
                widget.ground ?? (widget.flowing ? colors.ask : colors.page),
            cover: widget.cover,
          ),
        ),
      ),
    );
    final child = widget.child;
    if (child == null) return SizedBox.expand(child: paint);
    return Stack(
      children: [
        Positioned.fill(child: paint),
        child,
      ],
    );
  }
}

class SilkPainter extends CustomPainter {
  SilkPainter({
    required this.time,
    required this.shader,
    required this.pigment,
    required this.flow,
    required this.strength,
    required this.ground,
    required this.cover,
  }) : super(repaint: time);

  final ValueListenable<double> time;
  final ui.FragmentShader? shader;
  final Pigment pigment;
  final SilkFlow flow;
  final double strength;
  final Color ground;
  final bool cover;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final silk = shader;
    canvas.drawRect(rect, silk == null ? _gradient(rect) : _silk(silk, size));
  }

  Paint _silk(ui.FragmentShader silk, Size size) {
    var at = 0;
    void set(double v) => silk.setFloat(at++, v);
    void colour(Color c) {
      set(c.r);
      set(c.g);
      set(c.b);
    }

    set(size.width);
    set(size.height);
    set(time.value);
    set(
      ThemeData.estimateBrightnessForColor(ground) == Brightness.dark ? 1 : 0,
    );
    set(cover ? 1 : 0);
    set(flow.index.toDouble());
    set(strength);
    colour(pigment.deep);
    colour(pigment.bright);
    colour(ground);
    return Paint()..shader = silk;
  }

  /// The still stand-in: colour gathered at the top right.
  Paint _gradient(Rect rect) => Paint()
    ..shader = ui.Gradient.linear(
      rect.topRight,
      rect.bottomLeft,
      cover
          ? [pigment.bright, pigment.deep]
          : [
              Color.lerp(ground, pigment.deep, SilkTokens.fallbackShare)!,
              ground,
            ],
    );

  @override
  bool shouldRepaint(SilkPainter old) =>
      old.shader != shader ||
      old.pigment != pigment ||
      old.flow != flow ||
      old.strength != strength ||
      old.ground != ground ||
      old.cover != cover;
}
