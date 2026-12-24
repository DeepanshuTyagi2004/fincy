import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/routes.dart';
import '../app/theme/control_tokens.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_type.dart';
import '../app/theme/tokens.dart';
import '../app/theme/frame_tokens.dart';
import 'poster_text.dart';

/// The top of a full screen: a bare back button and the optional [action] on
/// one line, the large [title] under them. With [root] (a tab's own page) there
/// is no back button and the title shares its line with the [action]. A deep
/// link opens the screen as the only route, so back then goes home. At large
/// text ([TextScaling.stackButtons]) the title is smaller and shares one line
/// with the back button, so a small phone keeps room for the page.
class FincyScreenHeader extends StatelessWidget {
  const FincyScreenHeader({
    super.key,
    required this.title,
    this.action,
    this.onBack,
    this.root = false,
    this.backKey,
    this.oneLine = false,
  });

  final String title;

  /// A 48 dp control (or a row of them) for the right edge.
  final Widget? action;

  /// Replaces the back button's own pop-or-home (a screen that must decide
  /// where back goes, such as the scanner behind the app lock).
  final VoidCallback? onBack;

  final bool root;

  /// The key of the back button's box.
  final Key? backKey;

  /// At large text, shrink the title to fit beside the back button rather than
  /// wrap it: a second line costs a small phone too much of the page.
  final bool oneLine;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final compact =
        MediaQuery.textScalerOf(context).scale(1) >= TextScaling.stackButtons;
    final heading = Semantics(
      header: true,
      child: compact && oneLine
          ? Text(
              title,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: FrameTokens.posterMaxScale),
              style: FincyType.heading.copyWith(color: colors.text),
            )
          : PosterText(
              title,
              style: (compact ? FincyType.heading : FincyType.say34).copyWith(
                color: colors.text,
              ),
            ),
    );
    if (root) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(
          start: Space.screen,
          end: Space.s8,
          top: Space.s8,
          bottom: Space.s8,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Space.minTarget),
          child: Row(
            children: [
              Expanded(child: heading),
              ?action,
            ],
          ),
        ),
      );
    }
    final back = SizedBox.square(
      key: backKey,
      dimension: Space.minTarget,
      child: FincyBackButton(
        color: colors.text,
        onPressed:
            onBack ??
            () => context.canPop() ? context.pop() : context.go(Routes.home),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 8 in, so the icons' edges line up with the 20 side margin.
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s8),
            child: Row(
              children: [
                back,
                if (compact)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Space.s8),
                      child: oneLine
                          ? FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: heading,
                            )
                          : heading,
                    ),
                  )
                else
                  const Spacer(),
                ?action,
              ],
            ),
          ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.screen,
                vertical: Space.s4,
              ),
              child: heading,
            ),
        ],
      ),
    );
  }
}

/// The thin chevron of the picks, in place of the platform's arrow.
const backChevron = Icon(CupertinoIcons.chevron_back, size: ControlTokens.icon);

/// The one back button: a [BackButton] drawn with [backChevron].
class FincyBackButton extends StatelessWidget {
  const FincyBackButton({super.key, required this.onPressed, this.color});

  final VoidCallback onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => Theme(
    data: Theme.of(context).copyWith(
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => backChevron,
      ),
    ),
    child: BackButton(color: color, onPressed: onPressed),
  );
}
