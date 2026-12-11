import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/theme/fincy_colors.dart';
import '../app/theme/fincy_motion.dart';
import '../app/theme/tokens.dart';
import 'fincy_card.dart';

/// Opens a Fincy bottom sheet: rises on the spring curve (560 ms, 300 ms
/// back), appears at once under reduced motion, and lifts above the keyboard.
Future<T?> showFincyBottomSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  String? title,
}) {
  final reduced = MediaQuery.disableAnimationsOf(context);
  // The sheet lives on the root navigator, above a provider scope nested
  // around the page that opened it: it gets that same scope.
  final scope = context
      .findAncestorWidgetOfExactType<UncontrolledProviderScope>()
      ?.container;
  return showModalBottomSheet<T>(
    context: context,
    // Above the shell and its floating nav bar, whichever tab opened it.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.fincyColors.bg.withValues(alpha: 0),
    elevation: 0,
    constraints: const BoxConstraints(maxWidth: Sizes.maxContentWidth),
    sheetAnimationStyle: reduced
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: FincyDurations.sheetOpen,
            curve: FincyCurves.spring,
            reverseDuration: FincyDurations.sheetClose,
            reverseCurve: FincyCurves.accelerate,
          ),
    builder: (context) {
      final sheet = FincyBottomSheet(title: title, child: builder(context));
      return scope == null
          ? sheet
          : UncontrolledProviderScope(container: scope, child: sheet);
    },
  );
}

/// Completes once the close animation of a sheet that has just been popped is
/// over (at once when [reduced], the reduced-motion flag read before the sheet
/// opened). A sheet's own future completes when it is popped, while it still
/// slides down: anything that starts motion behind it (a card flying off)
/// waits for this first.
Future<void> sheetClosed({required bool reduced}) => reduced
    ? Future<void>.value()
    : Future<void>.delayed(FincyDurations.sheetClose);

/// The sheet surface: rounded top, drag handle, optional title, scrollable
/// content that stays clear of the keyboard and the home indicator. A
/// [pinned] footer stays below the scrolling content, always in view.
class FincyBottomSheet extends StatelessWidget {
  const FincyBottomSheet({
    super.key,
    this.title,
    required this.child,
    this.pinned,
  });

  final String? title;
  final Widget child;
  final Widget? pinned;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FincyCard(
        radius: Radii.hero,
        flatBottom: true,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    Space.s24,
                    Space.s12,
                    Space.s24,
                    pinned == null ? Space.s24 : Space.s8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ExcludeSemantics(
                          child: SizedBox(
                            width: Space.s32,
                            height: Space.s4,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.surface3,
                                borderRadius: BorderRadius.circular(Radii.pill),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (title != null) ...[
                        const SizedBox(height: Space.s16),
                        Semantics(
                          header: true,
                          child: Text(title!, style: text.titleLarge),
                        ),
                      ],
                      const SizedBox(height: Space.s16),
                      child,
                    ],
                  ),
                ),
              ),
              if (pinned != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    Space.s24,
                    Space.s8,
                    Space.s24,
                    Space.s16,
                  ),
                  child: pinned,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
