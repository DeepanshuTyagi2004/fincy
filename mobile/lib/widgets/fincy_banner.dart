import 'package:flutter/material.dart';

import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/frame_tokens.dart';
import '../app/theme/pigments.dart';
import '../app/theme/tokens.dart';
import 'app_tile.dart';
import 'control_tap.dart';
import 'fincy_button.dart';
import 'silk.dart';

/// The four banner looks: a tinted card with an icon (`soft`), a full-width
/// strip of colour, plain words between two hairlines (`line`) and a small
/// card on silk.
enum FincyBannerStyle { soft, strip, line, silk }

/// A notice on a page: what is wrong or waiting ([title], [detail]), one thing
/// to do about it and a way to put it away. [category] colours it; without one
/// it takes the plain brass. A `strip` draws the dismiss action as a close
/// button and runs edge to edge, so give it no side padding.
class FincyBanner extends StatelessWidget {
  const FincyBanner({
    super.key,
    required this.title,
    this.style = FincyBannerStyle.soft,
    this.detail,
    this.icon = Icons.info_outline_rounded,
    this.category,
    this.actionLabel,
    this.onAction,
    this.dismissLabel,
    this.onDismiss,
    this.actionKey,
    this.dismissKey,
  }) : assert((actionLabel == null) == (onAction == null)),
       assert((dismissLabel == null) == (onDismiss == null));

  final String title;
  final FincyBannerStyle style;
  final String? detail;

  /// Shown by the `soft` style only.
  final IconData icon;
  final String? category;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? dismissLabel;
  final VoidCallback? onDismiss;

  /// Keys for the two controls, for tests and focus.
  final Key? actionKey;
  final Key? dismissKey;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: switch (style) {
      FincyBannerStyle.soft => _soft(context),
      FincyBannerStyle.strip => _strip(context),
      FincyBannerStyle.line => _line(context),
      FincyBannerStyle.silk => _silk(context),
    },
  );

  Pigment get _pigment =>
      category == null ? Pigments.plain : Pigments.of(category!);

  List<Widget> _words(FincyColors colors) => [
    Text(
      title,
      style: FincyType.p.copyWith(
        fontWeight: FontWeight.w500,
        color: colors.text,
      ),
    ),
    if (detail != null)
      Padding(
        padding: const EdgeInsets.only(top: Space.s4),
        child: Text(detail!, style: FincyType.s.copyWith(color: colors.soft)),
      ),
  ];

  Widget _links(FincyColors colors) => Wrap(
    spacing: Space.s16,
    children: [
      if (actionLabel != null)
        _Link(
          key: actionKey,
          label: actionLabel!,
          onTap: onAction!,
          color: colors.text,
        ),
      if (dismissLabel != null)
        _Link(
          key: dismissKey,
          label: dismissLabel!,
          onTap: onDismiss!,
          color: colors.soft,
        ),
    ],
  );

  Widget _soft(BuildContext context) {
    final colors = context.fincyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.raised,
        borderRadius: BorderRadius.circular(FrameTokens.bannerRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.s16,
          Space.s12,
          Space.s16,
          Space.s4,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: Space.s4),
              child: category == null
                  ? FincyAppTile.icon(
                      icon,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Pigments.plain.bright
                          : Pigments.plain.deep,
                    )
                  : FincyAppTile.icon(icon, category: category),
            ),
            const SizedBox(width: Space.s12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ..._words(colors),
                  if (actionLabel == null && dismissLabel == null)
                    const SizedBox(height: Space.s8)
                  else
                    _links(colors),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(BuildContext context) {
    final colors = context.fincyColors;
    final rule = BorderSide(color: colors.line);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: rule, bottom: rule),
      ),
      child: Padding(
        padding: const EdgeInsets.only(top: Space.s12, bottom: Space.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ..._words(colors),
            if (actionLabel == null && dismissLabel == null)
              const SizedBox(height: Space.s8)
            else
              _links(colors),
          ],
        ),
      ),
    );
  }

  Widget _strip(BuildContext context) {
    final words = Text(
      detail == null ? title : '$title\n$detail',
      style: FincyType.p.copyWith(
        fontWeight: FontWeight.w500,
        color: FrameTokens.onDye,
      ),
    );
    final action = actionLabel == null
        ? null
        : _Link(
            key: actionKey,
            label: actionLabel!,
            onTap: onAction!,
            color: FrameTokens.onDye,
          );
    return ColoredBox(
      color: _pigment.bright,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FrameTokens.stripHeight),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: Space.screen,
            end: Space.s8,
            top: Space.s4,
            bottom: Space.s4,
          ),
          child: Row(
            children: [
              Expanded(
                // At large text the action drops under the words.
                child: stackButtons(context) && action != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [words, action],
                      )
                    : words,
              ),
              if (action != null && !stackButtons(context)) ...[
                const SizedBox(width: Space.s12),
                action,
              ],
              if (dismissLabel != null)
                IconButton(
                  key: dismissKey,
                  tooltip: dismissLabel,
                  icon: const Icon(
                    Icons.close_rounded,
                    size: ControlTokens.smallIcon,
                    color: FrameTokens.onDye,
                  ),
                  onPressed: onDismiss,
                )
              else
                const SizedBox(width: Space.s12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _silk(BuildContext context) {
    final colors = context.fincyColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.card),
      child: ColoredBox(
        color: colors.ask,
        child: Silk(
          pigment: _pigment,
          flow: SilkFlow.ribbon,
          child: Padding(
            padding: const EdgeInsets.all(Space.screen),
            child: OnAskCard(
              child: Builder(
                builder: (context) {
                  final turned = context.fincyColors;
                  return SizedBox(
                    width: double.infinity,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: FrameTokens.bannerSilk),
                        Text(
                          title,
                          style: FincyType.heading.copyWith(color: turned.text),
                        ),
                        if (detail != null)
                          Padding(
                            padding: const EdgeInsets.only(top: Space.s4),
                            child: Text(
                              detail!,
                              style: FincyType.s.copyWith(color: turned.soft),
                            ),
                          ),
                        if (actionLabel != null || dismissLabel != null)
                          Padding(
                            padding: const EdgeInsets.only(top: Space.s12),
                            child: Wrap(
                              spacing: Space.s8,
                              runSpacing: Space.s8,
                              children: [
                                if (actionLabel != null)
                                  FincyButton(
                                    key: actionKey,
                                    label: actionLabel!,
                                    onPressed: onAction,
                                    expand: false,
                                  ),
                                if (dismissLabel != null)
                                  FincyButton(
                                    key: dismissKey,
                                    label: dismissLabel!,
                                    onPressed: onDismiss,
                                    kind: FincyButtonKind.secondary,
                                    expand: false,
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An underlined word that acts, in a 48 dp target.
class _Link extends StatelessWidget {
  const _Link({
    super.key,
    required this.label,
    required this.onTap,
    required this.color,
  });

  final String label;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: ControlTap(
      onTap: onTap,
      radius: Radii.small,
      child: Align(
        widthFactor: 1,
        heightFactor: 1,
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          label,
          style: FincyType.p.copyWith(
            fontWeight: FontWeight.w500,
            color: color,
            decoration: TextDecoration.underline,
            decorationColor: color,
          ),
        ),
      ),
    ),
  );
}
