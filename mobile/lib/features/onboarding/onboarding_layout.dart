import 'package:flutter/material.dart';

import '../../app/theme/fincy_colors.dart';
import '../../app/theme/tokens.dart';
import '../../widgets/fincy_scaffold.dart';

/// The frame of an onboarding screen: the title and [content] scroll, the
/// [actions] stay pinned at the bottom so the way forward is always on screen.
class OnboardingLayout extends StatelessWidget {
  const OnboardingLayout({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
  });

  final String title;
  final List<Widget> content;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FincyScaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Space.screen,
                Space.s32,
                Space.screen,
                Space.s16,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: text.headlineLarge),
                  ),
                  const SizedBox(height: Space.s16),
                  ...content,
                ],
              ),
            ),
          ),
          Padding(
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
        ],
      ),
    );
  }
}

/// A body paragraph in the secondary text colour.
class OnboardingText extends StatelessWidget {
  const OnboardingText(this.text, {super.key, this.liveRegion = false});

  final String text;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: liveRegion,
    child: Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge!.copyWith(color: context.fincyColors.text2),
    ),
  );
}
