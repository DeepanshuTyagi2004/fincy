import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/routes.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';

/// The top bar of a full Premium screen: a glass back button and the title.
/// A deep link opens the screen as the only route, so back then goes home.
class PremiumHeader extends StatelessWidget {
  const PremiumHeader({super.key, this.title});

  final String? title;

  @override
  Widget build(BuildContext context) {
    final colors = context.fincyColors;
    final title = this.title;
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
                key: const ValueKey('premium-back'),
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go(Routes.home),
              ),
            ),
          ),
          Expanded(
            child: title == null
                ? const SizedBox.shrink()
                : Semantics(
                    header: true,
                    child: Text(
                      title,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
          ),
          // Balances the back button so the title stays centred.
          const SizedBox.square(dimension: Space.minTarget),
        ],
      ),
    );
  }
}
