import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/first_run_tokens.dart';
import '../app/theme/tokens.dart';
import 'fincy_scaffold.dart';
import 'fincy_card.dart';
import 'rings.dart';
import 'satellite.dart';

/// The frame of a first-run screen (prototype `fpage`): the hero (rings and
/// headline) at the top, supporting [body] under it, and everything the user
/// types or taps in [actions], pinned in a block at the bottom.
///
/// The hero and body scroll when they are taller than the space above the
/// actions; spare height is shared evenly around them so no screen shows one
/// big hole. The action block scrolls on its own only when it would take more
/// than [FirstRunTokens.actionsMaxShare] of the screen (a small phone at a
/// large text scale, or the keyboard open): it stays reachable and the hero
/// never overflows. While the keyboard is open the hero drops its art and
/// keeps the headline, so the field never sits under a cut-off picture. [top]
/// (a back button) stays fixed above the hero.
class FirstRunScaffold extends StatelessWidget {
  const FirstRunScaffold({
    super.key,
    this.top,
    required this.hero,
    this.body = const [],
    required this.actions,
  });

  final Widget? top;
  final Widget hero;
  final List<Widget> body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    // Read here: the frame's Scaffold hides the keyboard inset from its body.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return FincyScaffold(
      body: _KeyboardOpen(
        open: keyboard,
        child: LayoutBuilder(
          builder: (context, box) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?top,
              Expanded(
                child: FirstRunContent(hero: hero, body: body),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: box.maxHeight * FirstRunTokens.actionsMaxShare,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    Space.screen,
                    Space.s8,
                    Space.screen,
                    Space.s24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, action) in actions.indexed) ...[
                        if (i > 0) const SizedBox(height: Space.s12),
                        action,
                      ],
                    ],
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

/// Whether the keyboard covers the screen, for the hero to drop its art.
class _KeyboardOpen extends InheritedWidget {
  const _KeyboardOpen({required this.open, required super.child});

  final bool open;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KeyboardOpen>()?.open ??
      false;

  @override
  bool updateShouldNotify(_KeyboardOpen old) => open != old.open;
}

/// A first-run back button, at the same place on every screen that has one.
class FirstRunBack extends StatelessWidget {
  const FirstRunBack({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: Space.s8, top: Space.s8),
      child: IconButton(
        tooltip: MaterialLocalizations.of(context).backButtonTooltip,
        icon: const Icon(Icons.arrow_back),
        onPressed: onPressed,
      ),
    ),
  );
}

/// The scrolling part of a first-run screen: [hero] and [body] with spare
/// height shared evenly around them, and never less than [Space.s24] between
/// the two. Also the page of a swipe screen, where [pinHero] holds the hero
/// at the top so it stays put from page to page.
class FirstRunContent extends StatelessWidget {
  const FirstRunContent({
    super.key,
    required this.hero,
    this.body = const [],
    this.pinHero = false,
  });

  final Widget hero;
  final List<Widget> body;
  final bool pinHero;

  static const _gutter = EdgeInsets.fromLTRB(
    Space.screen,
    Space.s16,
    Space.screen,
    Space.s16,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, area) => _HeroRoom(
      // Only a lone, centred hero is shrunk to fit; with a body under it or a
      // pinned page the content scrolls as it is.
      height: body.isEmpty && !pinHero && area.hasBoundedHeight
          ? math.max(0, area.maxHeight - _gutter.vertical)
          : null,
      child: _EdgeFade(
        child: SingleChildScrollView(
          padding: _gutter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, area.maxHeight - _gutter.vertical),
            ),
            child: Column(
              mainAxisAlignment: pinHero
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                hero,
                if (body.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: Space.s24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: body,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The height a lone hero may fill without scrolling; null when it may grow.
class _HeroRoom extends InheritedWidget {
  const _HeroRoom({required this.height, required super.child});

  final double? height;

  static double? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_HeroRoom>()?.height;

  @override
  bool updateShouldNotify(_HeroRoom old) => height != old.height;
}

/// Fades the content out over the gutter at the top and bottom edges, so
/// content that scrolls (a small phone, a large text scale) slides under a
/// soft edge instead of being cut by a hard line above the actions. When the
/// content fits, only the empty gutter is faded.
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final solid = context.fincyColors.bg;
    final clear = solid.withValues(alpha: 0);
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        final edge = math.min(
          Space.s16 / math.max(rect.height, Space.s16),
          FirstRunTokens.edgeFadeMaxShare,
        );
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [clear, solid, solid, clear],
          stops: [0, edge, 1 - edge, 1],
        ).createShader(rect);
      },
      child: child,
    );
  }
}

/// Rings with a centre object and satellites, then the headline: the hero of
/// a first-run screen, centred on the rings' axis. The rings shrink to fit a
/// narrow screen, and fold away while the keyboard is open. [wordmark] puts
/// the dot-matrix "fincy" above the rings (Welcome, Sign-in).
class FirstRunHero extends StatelessWidget {
  const FirstRunHero({
    super.key,
    this.rings,
    required this.title,
    this.subtitle,
    this.titleStyle,
    this.wordmark = false,
  });

  final Widget? rings;
  final String title;
  final String? subtitle;
  final bool wordmark;

  /// Replaces the headline style (the SMS screen's long title).
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final rings = this.rings;
    final art = !_KeyboardOpen.of(context) && (rings != null || wordmark);
    return _ArtAboveText(
      room: _HeroRoom.of(context),
      children: [
        _Fold(
          child: !art
              ? const SizedBox(width: double.infinity)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (wordmark) ...[
                      const FirstRunWordmark(),
                      const SizedBox(height: Space.s12),
                    ],
                    if (rings != null) ...[
                      Flexible(
                        child: Center(
                          child: FittedBox(fit: BoxFit.scaleDown, child: rings),
                        ),
                      ),
                      const SizedBox(height: Space.s24),
                    ],
                  ],
                ),
        ),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: titleStyle ?? text.headlineLarge,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: Space.s8),
              FirstRunText(subtitle!, centered: true),
            ],
          ],
        ),
      ],
    );
  }
}

/// The hero's art over its text. The text keeps its full size; the art (its
/// rings scale down) gets what is left of [room], but never less than
/// [FirstRunTokens.heroArtMin]. When even that does not fit, the hero grows
/// past [room] and the content scrolls. A null [room] leaves the art at its
/// natural size.
class _ArtAboveText extends MultiChildRenderObjectWidget {
  const _ArtAboveText({required this.room, required super.children})
    : assert(children.length == 2);

  final double? room;

  @override
  _RenderArtAboveText createRenderObject(BuildContext context) =>
      _RenderArtAboveText(room);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderArtAboveText renderObject,
  ) => renderObject.room = room;
}

class _HeroParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderArtAboveText extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _HeroParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _HeroParentData> {
  _RenderArtAboveText(this._room);

  double? _room;
  set room(double? value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeroParentData) {
      child.parentData = _HeroParentData();
    }
  }

  @override
  void performLayout() {
    final art = firstChild!;
    final words = childAfter(art)!;
    final width = constraints.maxWidth;
    words.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    final room = _room;
    final artMax = room == null
        ? double.infinity
        : math.max(room - words.size.height, FirstRunTokens.heroArtMin);
    art.layout(
      BoxConstraints(maxWidth: width, maxHeight: artMax),
      parentUsesSize: true,
    );
    (art.parentData! as _HeroParentData).offset = Alignment.topCenter
        .alongOffset(Offset(width - art.size.width, 0));
    (words.parentData! as _HeroParentData).offset = Offset(0, art.size.height);
    size = constraints.constrain(
      Size(width, art.size.height + words.size.height),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// Animates the hero art folding away and back; with reduced motion the
/// change is instant (an [AnimatedSize] of zero length asserts on resize).
class _Fold extends StatelessWidget {
  const _Fold({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: FincyDurations.m,
          curve: FincyCurves.standard,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// A paragraph in the secondary text colour.
class FirstRunText extends StatelessWidget {
  const FirstRunText(
    this.text, {
    super.key,
    this.centered = false,
    this.liveRegion = false,
  });

  final String text;
  final bool centered;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: liveRegion,
    child: Text(
      text,
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge!.copyWith(color: context.fincyColors.text2),
    ),
  );
}

/// The small heading over a group of rows ("Also sorted today").
class FirstRunLabel extends StatelessWidget {
  const FirstRunLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(
      start: Space.s4,
      bottom: Space.s8,
    ),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(
          context,
        ).textTheme.labelMedium!.copyWith(color: context.fincyColors.text2),
      ),
    ),
  );
}

/// "fincy" in the 5x7 dot font, lit dots only (prototype `.wm`). Decoration:
/// the headline under it names the app for screen readers.
class FirstRunWordmark extends StatelessWidget {
  const FirstRunWordmark({super.key});

  /// The prototype's `G` glyphs for f, i, n, c and y.
  static const _letters = [
    ['00110', '01001', '01000', '11100', '01000', '01000', '01000'],
    ['00100', '00000', '01100', '00100', '00100', '00100', '01110'],
    ['00000', '00000', '10110', '11001', '10001', '10001', '10001'],
    ['00000', '00000', '01110', '10000', '10000', '10001', '01110'],
    ['00000', '00000', '10001', '10001', '01111', '00001', '01110'],
  ];

  static List<Offset> _dots() {
    const step = FirstRunTokens.wordmarkStep;
    const r = FirstRunTokens.wordmarkDot;
    final dots = <Offset>[];
    var x = 0.0;
    for (final glyph in _letters) {
      for (final (row, bits) in glyph.indexed) {
        for (var col = 0; col < bits.length; col++) {
          if (bits[col] == '1') {
            dots.add(Offset(x + col * step + r, row * step + r));
          }
        }
      }
      x += (glyph.first.length + 1) * step;
    }
    return dots;
  }

  @override
  Widget build(BuildContext context) {
    const step = FirstRunTokens.wordmarkStep;
    const r = FirstRunTokens.wordmarkDot;
    final columns = _letters.fold(0, (n, g) => n + g.first.length + 1) - 1;
    final rows = _letters.first.length;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size((columns - 1) * step + r + r, (rows - 1) * step + r + r),
        painter: _WordmarkPainter(_dots(), context.fincyColors.text),
      ),
    );
  }
}

class _WordmarkPainter extends CustomPainter {
  _WordmarkPainter(this.dots, this.color);

  final List<Offset> dots;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (final dot in dots) {
      canvas.drawCircle(dot, FirstRunTokens.wordmarkDot, paint);
    }
  }

  @override
  bool shouldRepaint(_WordmarkPainter old) => old.color != color;
}

/// A satellite on a ring: the dot (teal for [teal]), [label] and [value].
RingSatellite firstRunSatellite(
  double angle,
  String label, {
  String? value,
  bool teal = false,
  int? ring,
  IconData? icon,
}) => RingSatellite(
  angle: angle,
  ring: ring,
  child: Satellite(
    leading: icon == null ? _Dot(teal: teal) : Icon(icon, size: Sizes.pillIcon),
    label: label,
    value: value,
  ),
);

class _Dot extends StatelessWidget {
  const _Dot({required this.teal});

  final bool teal;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return SizedBox.square(
      dimension: Sizes.badgeDot,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: teal ? colors.accent : colors.text3,
        ),
      ),
    );
  }
}

enum FirstRunTone { accent, muted, warn }

/// A glass disc holding one glyph: the centre of the permission screens
/// (prototype `.fr-ic`).
class FirstRunDisc extends StatelessWidget {
  const FirstRunDisc({
    super.key,
    required this.icon,
    required this.diameter,
    this.tone = FirstRunTone.accent,
  });

  final IconData icon;
  final double diameter;
  final FirstRunTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final color = switch (tone) {
      FirstRunTone.accent => colors.accent,
      FirstRunTone.muted => colors.text2,
      FirstRunTone.warn => colors.error,
    };
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: diameter,
        child: FincyCard(
          radius: Radii.pill,
          selected: tone == FirstRunTone.accent,
          child: Icon(icon, size: FirstRunTokens.glyph, color: color),
        ),
      ),
    );
  }
}

/// A glass row: an optional leading glyph tile, a bold [title] and a [body]
/// line (prototype `.pt.gr`).
class FirstRunRow extends StatelessWidget {
  const FirstRunRow({
    super.key,
    this.icon,
    this.number,
    required this.title,
    this.body,
  });

  final IconData? icon;
  final int? number;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s12),
      child: FincyCard(
        padding: FincyCard.inset,
        child: Semantics(
          container: true,
          child: Row(
            children: [
              ExcludeSemantics(
                child: SizedBox.square(
                  dimension: Sizes.tile,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.accentSoft,
                    ),
                    child: Center(
                      child: number == null
                          ? Icon(
                              icon,
                              size: Sizes.tileIcon,
                              color: colors.accent,
                            )
                          : Text(
                              '$number',
                              style: text.labelLarge!.copyWith(
                                color: colors.accent,
                              ),
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: Space.s12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: text.titleMedium),
                    if (body != null)
                      Text(
                        body!,
                        style: text.bodyMedium!.copyWith(color: colors.text2),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
