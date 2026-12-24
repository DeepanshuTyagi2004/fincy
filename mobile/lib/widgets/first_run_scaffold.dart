import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/theme/frame_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/first_run_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import '../l10n/gen/app_localizations.dart';
import 'fincy_icon_button.dart';
import 'fincy_scaffold.dart';
import 'silk.dart';

/// The frame of a first-run screen: the [hero] (headline or silk card) at the
/// top, supporting [body] under it, and everything the user types or taps in
/// [actions], pinned at the bottom.
///
/// The hero and body scroll when they are taller than the space above the
/// actions. The action block scrolls on its own only when it would take more
/// than [FirstRunTokens.actionsMaxShare] of the screen (a small phone at a
/// large text scale, or the keyboard open). [top] (a back button or the step
/// numeral) stays fixed above the hero.
class FirstRunScaffold extends StatelessWidget {
  const FirstRunScaffold({
    super.key,
    this.top,
    required this.hero,
    this.body = const [],
    required this.actions,
    this.backdrop,
    this.foldTop = false,
  });

  /// [top] is decoration that gives its room to the keyboard. Leave it false
  /// for a back button.
  final bool foldTop;

  final Widget? top;
  final Widget hero;
  final List<Widget> body;
  final List<Widget> actions;

  /// Decoration behind the whole screen, under the status bar too.
  final Widget? backdrop;

  @override
  Widget build(BuildContext context) {
    // Read here: the frame's Scaffold hides the keyboard inset from its body.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return FincyScaffold(
      background: backdrop,
      body: LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The keyboard needs the room; a stand-in keeps the field's place
            // in the tree, so it does not lose focus.
            if (top case final top?)
              foldTop && keyboard ? const SizedBox.shrink() : top,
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
                      if (i > 0) const SizedBox(height: Space.s8),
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

/// A first-run back button, at the same place on every screen that has one.
class FirstRunBack extends StatelessWidget {
  const FirstRunBack({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Padding(
      padding: const EdgeInsetsDirectional.only(start: Space.s8, top: Space.s8),
      child: FincyIconButton(
        icon: Icons.chevron_left_rounded,
        label: MaterialLocalizations.of(context).backButtonTooltip,
        onPressed: onPressed,
      ),
    ),
  );
}

/// The scrolling part of a first-run screen: [hero], then [body].
class FirstRunContent extends StatelessWidget {
  const FirstRunContent({super.key, required this.hero, this.body = const []});

  final Widget hero;
  final List<Widget> body;

  @override
  Widget build(BuildContext context) => _EdgeFade(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.screen,
        vertical: Space.s16,
      ),
      child: Column(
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
  );
}

/// Fades the content out over the gutter at the top and bottom edges, so
/// content that scrolls slides under a soft edge instead of a hard cut.
class _EdgeFade extends StatelessWidget {
  const _EdgeFade({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final solid = context.fincyColors.text;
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

/// The headline of a first-run screen and the line under it.
class FirstRunHero extends StatelessWidget {
  const FirstRunHero({
    super.key,
    required this.title,
    this.subtitle,
    this.titleStyle,
    this.color,
    this.centered = false,
  });

  /// Headline and subtitle in the middle, not at the start.
  final bool centered;

  /// The ink of the headline; the page's when null. A silk card passes its own.
  final Color? color;

  final String title;
  final String? subtitle;

  /// Replaces the headline style.
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: FrameTokens.posterMaxScale,
          child: Text(
            title,
            textAlign: centered ? TextAlign.center : null,
            style: (titleStyle ?? FincyType.say34).copyWith(
              color: color ?? context.fincyColors.text,
            ),
          ),
        ),
      ),
      if (subtitle != null) ...[
        const SizedBox(height: Space.s12),
        FirstRunText(
          subtitle!,
          centered: centered,
          color: color?.withValues(alpha: FirstRunTokens.silkSoft),
        ),
      ],
    ],
  );
}

/// A black and brass card with silk flowing in it and light words on it. With [onTap] the whole card is a
/// button.
class FirstRunSilkCard extends StatelessWidget {
  const FirstRunSilkCard({
    super.key,
    required this.children,
    this.minHeight = 0,
    this.onTap,
  });

  final List<Widget> children;

  /// The card is at least this tall; spare height goes between [children].
  final double minHeight;
  final VoidCallback? onTap;

  /// The ink of words on the card.
  static const Color ink = Pigments.onBrass;

  /// The quieter ink.
  static Color get soft => ink.withValues(alpha: FirstRunTokens.silkSoft);

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.card),
    child: Silk(
      pigment: Pigments.brass,
      flowing: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: double.infinity,
              minHeight: minHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.screen),
              child: DefaultTextStyle.merge(
                style: FincyType.body.copyWith(color: ink),
                child: IconTheme.merge(
                  data: const IconThemeData(color: ink),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: children,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A paragraph in the quieter ink.
class FirstRunText extends StatelessWidget {
  const FirstRunText(
    this.text, {
    super.key,
    this.centered = false,
    this.liveRegion = false,
    this.small = false,
    this.color,
  });

  /// The quiet ink of the page when null.
  final Color? color;

  final String text;
  final bool centered;
  final bool liveRegion;
  final bool small;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: liveRegion,
    child: Text(
      text,
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: (small ? FincyType.s : FincyType.p).copyWith(
        color: color ?? context.fincyColors.soft,
      ),
    ),
  );
}

/// "fincy", for the screens that name the app.
class FirstRunWordmark extends StatelessWidget {
  const FirstRunWordmark({super.key, this.color});

  /// The ink when null.
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    AppLocalizations.of(context).appName,
    style: FincyType.heading.copyWith(color: color ?? context.fincyColors.text),
  );
}

/// A numbered row: a large [number], a [title] and a [body] line, ruled off
/// from the row above.
class FirstRunRow extends StatelessWidget {
  const FirstRunRow({
    super.key,
    required this.number,
    required this.title,
    this.body,
  });

  final int number;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: Space.s16),
      child: Semantics(
        container: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: FirstRunTokens.stepColumn,
              ),
              child: Text(
                '$number',
                style: FincyType.n32.copyWith(color: colors.text),
              ),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: FincyType.heading.copyWith(color: colors.text),
                  ),
                  if (body != null)
                    Text(
                      body!,
                      style: FincyType.p.copyWith(color: colors.soft),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
