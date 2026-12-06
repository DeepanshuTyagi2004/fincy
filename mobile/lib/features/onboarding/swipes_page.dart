import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/auth/auth_state.dart';
import '../../app/theme/fincy_colors.dart';
import '../../app/theme/fincy_motion.dart';
import '../../app/theme/tokens.dart';
import '../../l10n/gen/app_localizations.dart';
import '../../widgets/fincy_button.dart';
import '../../widgets/fincy_scaffold.dart';
import '../../widgets/orb.dart';
import 'onboarding_flow.dart';

/// Three swipeable pages that say what Fincy does, before the permissions.
class SwipesPage extends ConsumerStatefulWidget {
  const SwipesPage({super.key});

  @override
  ConsumerState<SwipesPage> createState() => _SwipesPageState();
}

class _SwipesPageState extends ConsumerState<SwipesPage> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() =>
      ref.read(onboardingFlowProvider).advance(OnboardingStep.swipes);

  void _next(int last) {
    if (_page >= last) {
      unawaited(_finish());
      return;
    }
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) {
      _pages.jumpToPage(_page + 1);
    } else {
      unawaited(
        _pages.nextPage(duration: FincyDurations.m, curve: Curves.easeOut),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final text = Theme.of(context).textTheme;
    final colors = context.fincyColors;
    final slides = [
      (l10n.swipesTitle1, l10n.swipesBody1, 'guest'),
      (l10n.swipesTitle2, l10n.swipesBody2, 'friends'),
      (l10n.swipesTitle3, l10n.swipesBody3, 'me'),
    ];
    final last = slides.length - 1;
    return FincyScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (final (title, body, orb) in slides)
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(Space.screen),
                    child: Column(
                      children: [
                        const SizedBox(height: Space.s48),
                        Orb(id: orb, size: Sizes.heroOrb),
                        const SizedBox(height: Space.s32),
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: text.headlineLarge,
                          ),
                        ),
                        const SizedBox(height: Space.s12),
                        Text(
                          body,
                          textAlign: TextAlign.center,
                          style: text.bodyLarge!.copyWith(color: colors.text2),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Semantics(
            label: l10n.swipesPage(_page + 1, slides.length),
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < slides.length; i++)
                    Padding(
                      padding: const EdgeInsets.all(Space.s4),
                      child: SizedBox.square(
                        dimension: Sizes.pageDot,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _page ? colors.accent : colors.text3,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FincyButton(
                  label: _page == last ? l10n.swipesDone : l10n.swipesNext,
                  onPressed: () => _next(last),
                ),
                const SizedBox(height: Space.s12),
                FincyButton(
                  label: l10n.swipesSkip,
                  kind: FincyButtonKind.text,
                  onPressed: () => unawaited(_finish()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
