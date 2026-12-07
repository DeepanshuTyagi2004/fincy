import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';

/// The Home hero sculpture seen through reeded glass (MOTION.md §4): a
/// pre-rendered image per theme (`tool/render_hero.sh`) behind [child],
/// drifting slowly and faded out towards the bottom like the prototype's
/// `art-wrap` mask.
///
/// The art fills the widget's box, anchored at the top. The drift stops under
/// reduced motion.
class FlutedHero extends StatefulWidget {
  const FlutedHero({super.key, required this.child, this.animate = true});

  /// False holds the art still (tests, or a paused app).
  final bool animate;

  /// Drawn over the art (the glass hero card and greeting).
  final Widget child;

  @override
  State<FlutedHero> createState() => _FlutedHeroState();
}

class _FlutedHeroState extends State<FlutedHero>
    with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: FincyDurations.heroDrift,
    value: FincyMotion.heroRest,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncDrift();
  }

  @override
  void didUpdateWidget(FlutedHero old) {
    super.didUpdateWidget(old);
    _syncDrift();
  }

  void _syncDrift() {
    if (MediaQuery.disableAnimationsOf(context) || !widget.animate) {
      _drift.stop();
      _drift.value = FincyMotion.heroRest;
    } else if (!_drift.isAnimating) {
      _drift.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final asset = dark
        ? 'assets/images/hero_dark.png'
        : 'assets/images/hero_light.png';

    final art = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _drift,
        builder: (context, image) {
          final t = FincyCurves.drift.transform(_drift.value);
          return Transform.scale(
            scale: FincyMotion.heroZoom,
            child: FractionalTranslation(
              translation: Offset(
                (t - FincyMotion.heroRest) * FincyMotion.heroDrift,
                0,
              ),
              child: image,
            ),
          );
        },
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
      ),
    );

    return Stack(
      children: [
        Positioned.fill(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [colors.bg, colors.bg, colors.bg.withValues(alpha: 0)],
              stops: const [0, HeroFade.solidUntil, 1],
            ).createShader(rect),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The art is zoomed past its box: clip it, or the overflow
                // sits outside the fade as a hard strip of unfaded flutes.
                ClipRect(child: art),
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        colors.bg.withValues(
                          alpha: dark
                              ? Opacities.heroTintDark
                              : Opacities.heroTintLight,
                        ),
                        colors.bg.withValues(alpha: 0),
                      ],
                      stops: const [0, HeroFade.topTintUntil],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}
