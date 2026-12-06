import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../app/routes.dart';
import '../app/theme/fincy_colors.dart';
import '../app/theme/tokens.dart';

/// The top of a full screen: a glass back button, the centred [title] and an
/// optional [action] on the right. A deep link opens the screen as the only
/// route, so back then goes home.
class FincyScreenHeader extends StatelessWidget {
  const FincyScreenHeader({super.key, required this.title, this.action});

  final String title;

  /// A 48 dp control for the right edge; an empty box of that size when null,
  /// so the title stays centred.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.screen,
        vertical: Space.s8,
      ),
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.glass,
              shape: BoxShape.circle,
              border: Border.all(color: colors.glassLine),
            ),
            child: SizedBox.square(
              dimension: Space.minTarget,
              child: BackButton(
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ),
          action ?? const SizedBox.square(dimension: Space.minTarget),
        ],
      ),
    );
  }
}
