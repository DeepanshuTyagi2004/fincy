import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/first_run_tokens.dart';
import '../app/theme/tokens.dart';
import 'fincy_scaffold.dart';
import 'glass_panel.dart';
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
/// never overflows. [top] (a back button) stays fixed above the hero.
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
    return FincyScaffold(
      body: LayoutBuilder(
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
    );
  }
}

/// The scrolling part of a first-run screen: [hero] and [body] with spare
/// height shared evenly around them. Also the page of a swipe screen.
class FirstRunContent extends StatelessWidget {
  const FirstRunContent({super.key, required this.hero, this.body = const []});

  final Widget hero;
  final List<Widget> body;

  static const _gutter = EdgeInsets.fromLTRB(
    Space.screen,
    Space.s16,
    Space.screen,
    Space.s16,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, area) => SingleChildScrollView(
      padding: _gutter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: math.max(0, area.maxHeight - _gutter.vertical),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            hero,
            if (body.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: body,
              ),
          ],
        ),
      ),
    ),
  );
}

/// Rings with a centre object and satellites, then the headline: the hero of
/// a first-run screen. The rings shrink to fit a narrow screen. With
/// [centered] false the headline starts at the leading edge (OTP, Shortcuts).
class FirstRunHero extends StatelessWidget {
  const FirstRunHero({
    super.key,
    this.rings,
    required this.title,
    this.subtitle,
    this.centered = true,
    this.titleStyle,
  });

  final Widget? rings;
  final String title;
  final String? subtitle;
  final bool centered;

  /// Replaces the headline style (the SMS screen's long title).
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final align = centered ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: centered
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.stretch,
      children: [
        if (rings != null) ...[
          Center(
            child: FittedBox(fit: BoxFit.scaleDown, child: rings),
          ),
          const SizedBox(height: Space.s24),
        ],
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: align,
            style: titleStyle ?? text.headlineLarge,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: Space.s8),
          FirstRunText(subtitle!, centered: centered),
        ],
      ],
    );
  }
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
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colors.glass,
            border: Border.all(color: colors.glassLine),
            boxShadow: tone == FirstRunTone.muted
                ? null
                : [
                    BoxShadow(
                      color: color.withValues(alpha: Opacities.shadowDark),
                      blurRadius: GlassTokens.blurSigma,
                    ),
                  ],
          ),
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
      child: GlassPanel(
        kind: GlassKind.solid,
        radius: Radii.tile,
        padding: const EdgeInsets.all(Space.s16),
        child: Semantics(
          container: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
